use std::io::{ErrorKind, Read, Write};
use std::net::TcpStream;
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

use mtproto_core::crypto::{OsRandom, RsaPublicKey};
use mtproto_core::handshake::{Handshake, HandshakeConfig, HandshakeStep};
use mtproto_core::rpc::{
    ApiEnvironment, RequestFlags, RequestId, RpcClient, RpcEvent, RpcRequest, SessionRole,
};
use mtproto_core::session::{Now, ServerSalt, Session, SessionConfig};

use mtproto_core::transport::{Framing, Incoming, TransportConfig, TransportStream};

const PROD_KEY: &str = "-----BEGIN RSA PUBLIC KEY-----\nMIIBCgKCAQEA6LszBcC1LGzyr992NzE0ieY+BSaOW622Aa9Bd4ZHLl+TuFQ4lo4g\n5nKaMBwK/BIb9xUfg0Q29/2mgIR6Zr9krM7HjuIcCzFvDtr+L0GQjae9H0pRB2OO\n62cECs5HKhT5DZ98K33vmWiLowc621dQuwKWSQKjWf50XYFw42h21P2KXUGyp2y/\n+aEyZ+uVgLLQbRA1dEjSDZ2iGRy12Mk5gpYc397aYp438fsJoHIgJ2lgMv5h7WY9\nt6N/byY9Nw9p21Og3AoXSL2q/2IJ1WRUhebgAdGVMlV1fkuOQoEzR7EdpqtQD9Cs\n5+bfo3Nhmcyvk5ftB0WkJ9z6bNZ7yxrP8wIDAQAB\n-----END RSA PUBLIC KEY-----";

fn now(start: Instant) -> Now {
    Now {
        mono: start.elapsed().as_secs_f64(),
        unix: SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap()
            .as_secs_f64(),
    }
}

fn read_into(socket: &mut TcpStream, stream: &mut TransportStream) -> bool {
    let mut buffer = [0u8; 65536];
    match socket.read(&mut buffer) {
        Ok(0) => panic!("connection closed"),
        Ok(read) => {
            stream.receive(&buffer[..read]).expect("receive");
            true
        }
        Err(error)
            if error.kind() == ErrorKind::WouldBlock || error.kind() == ErrorKind::TimedOut =>
        {
            false
        }
        Err(error) => panic!("read: {error}"),
    }
}

use mtproto_core::auth_key::AuthKey;
use std::{
    fs,
    os::unix::fs::OpenOptionsExt,
    process::{Command, Stdio},
};
const FILE: &str = "/work/loom-private/native.session";
const CLI: &str = "/build/core-linux-deps/aarch64-unknown-linux-gnu/debug/LinuxDialogs";
fn number(data: &[u8]) -> u32 {
    u32::from_le_bytes(data[..4].try_into().unwrap())
}
fn put(body: &mut Vec<u8>, data: &[u8]) {
    assert!(data.len() < 254);
    body.push(data.len() as u8);
    body.extend(data);
    while body.len() % 4 != 0 {
        body.push(0)
    }
}
fn save(dc: i32, key: &AuthKey, salt: i64) {
    let temp = format!("{FILE}.new");
    let mut f = fs::OpenOptions::new()
        .write(true)
        .create_new(true)
        .mode(0o600)
        .open(&temp)
        .unwrap();
    f.write_all(&dc.to_le_bytes()).unwrap();
    f.write_all(key.bytes()).unwrap();
    f.write_all(&salt.to_le_bytes()).unwrap();
    f.sync_all().unwrap();
    fs::rename(temp, FILE).unwrap();
}
fn main() {
    std::panic::set_hook(Box::new(|p| {
        eprintln!(
            "Native error at line {}",
            p.location().map_or(0, |l| l.line())
        )
    }));
    let mut env = String::new();
    std::io::stdin().read_to_string(&mut env).unwrap();
    let get = |name: &str| {
        env.lines()
            .filter_map(|s| s.trim().trim_start_matches("export ").split_once('='))
            .find(|(k, _)| k.trim() == name)
            .unwrap()
            .1
            .trim()
            .trim_matches(['\'', '"'])
    };
    let api_id: i32 = get("TELEGRAM_API_ID").parse().unwrap();
    let hash = get("TELEGRAM_API_HASH");
    assert_eq!(hash.len(), 32);
    let mut export = 0xb7e085feu32.to_le_bytes().to_vec();
    export.extend(api_id.to_le_bytes());
    put(&mut export, hash.as_bytes());
    export.extend(0x1cb5c415u32.to_le_bytes());
    export.extend([0; 4]);
    let history = std::env::args().nth(1).as_deref() == Some("--history");
    let folders = std::env::args().nth(1).as_deref() == Some("--folders");
    let suggestions = std::env::args().nth(1).as_deref() == Some("--suggestions");
    let swift = if suggestions {
        assert!(fs::exists(FILE).unwrap());
        Command::new(CLI).arg("--suggestions-request").output().unwrap()
    } else if folders {
        assert!(fs::exists(FILE).unwrap());
        Command::new(CLI).arg("--folders-request").output().unwrap()
    } else if history {
        assert!(fs::exists(FILE).unwrap());
        let mut proc = Command::new(CLI)
            .arg("--history-request")
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .spawn()
            .unwrap();
        proc.stdin
            .take()
            .unwrap()
            .write_all(env.lines().next().unwrap().as_bytes())
            .unwrap();
        proc.wait_with_output().unwrap()
    } else {
        Command::new(CLI)
            .arg(if std::env::args().nth(1).as_deref() == Some("--root") {
                "--root-request"
            } else {
                "--request"
            })
            .output()
            .unwrap()
    };
    assert!(swift.status.success());
    let request = swift.stdout;
    let start = Instant::now();
    let mut rng = OsRandom::new();
    let saved = if fs::exists(FILE).unwrap() {
        Some(fs::read(FILE).unwrap())
    } else {
        None
    };
    let mut dc_id = saved.as_ref().map_or(2, |v| number(v) as i32);
    let mut body = if saved.is_some() {
        request.to_vec()
    } else {
        export.clone()
    };
    'dc: for _ in 0..4 {
        let address = match dc_id {
            1 => "149.154.175.53:443",
            2 => "149.154.167.51:443",
            3 => "149.154.175.100:443",
            4 => "149.154.167.91:443",
            5 => "91.108.56.130:443",
            _ => panic!(),
        };
        eprintln!("Rust MTProto DC{dc_id}");
        let mut socket =
            TcpStream::connect_timeout(&address.parse().unwrap(), Duration::from_secs(8))
                .unwrap_or_else(|e| {
                    eprintln!("Connect: {}", e);
                    std::process::exit(2)
                });
        socket.set_nodelay(true).unwrap();
        socket
            .set_read_timeout(Some(Duration::from_millis(50)))
            .unwrap();
        let mut stream = TransportStream::new(
            &TransportConfig {
                framing: Framing::PaddedIntermediate,
                dc_id: dc_id as i16,
                secret: None,
                unix_time: now(start).unix as i32,
            },
            &mut rng,
        );

        let (key, salt, offset) = if let Some(v) = &saved {
            assert_eq!(v.len(), 268);
            (
                AuthKey::from_slice(&v[4..260]).unwrap(),
                i64::from_le_bytes(v[260..].try_into().unwrap()),
                0.0,
            )
        } else {
            let limit = Instant::now() + Duration::from_secs(20);
            let (mut handshake, mut packet) = Handshake::start(
                HandshakeConfig {
                    dc_id,
                    temp_key_expires_in: None,
                    public_keys: vec![RsaPublicKey::from_pem(PROD_KEY).unwrap()],
                },
                now(start).unix,
                &mut rng,
            );
            let result = loop {
                stream.send_packet(&packet, false, &mut rng);
                socket.write_all(&stream.take_outgoing()).unwrap();
                let reply = loop {
                    match stream.next_incoming().unwrap() {
                        Some(Incoming::Packet(reply)) => break reply,
                        Some(other) => panic!("unexpected {other:?}"),
                        None => {
                            assert!(Instant::now() < limit);
                            read_into(&mut socket, &mut stream);
                        }
                    }
                };
                match handshake
                    .on_packet(&reply, now(start).unix, None, &mut rng)
                    .unwrap()
                {
                    HandshakeStep::Send(next) => packet = next,
                    HandshakeStep::Done(result) => break result,
                }
            };
            (result.auth_key, result.server_salt, result.time_difference)
        };
        let current = now(start);
        let server_time = current.unix + offset;
        let salts = [ServerSalt {
            salt: salt,
            valid_since: server_time - 10.0,
            valid_until: server_time + 600.0,
        }];
        let mut session = Session::new(
            SessionConfig::default(),
            key.clone(),
            &salts,
            offset,
            current,
            &mut rng,
        );
        session.connection_opened(current);
        let environment = ApiEnvironment {
            layer: 240,
            api_id,
            device_model: "Loom Linux Rust".into(),
            system_version: "Linux".into(),
            app_version: "0.1".into(),
            system_lang_code: "en".into(),
            lang_pack: "".into(),
            lang_code: "en".into(),
            proxy: None,
            params: None,
            init_hash: "probe".into(),
            disable_updates: false,
        };
        let mut client = RpcClient::new(session, SessionRole::Main, Some(environment), None);
        let mut pending = false;
        let mut next = Instant::now();
        let mut id = 0;
        let mut updated = false;
        while start.elapsed().as_secs() < 360 {
            if !pending && Instant::now() >= next {
                id += 1;
                client.send(
                    RpcRequest {
                        id: RequestId(id),
                        body: body.clone(),
                        flags: RequestFlags {
                            automatic_flood_wait: false,
                            ..Default::default()
                        },
                        invoke_after: None,
                    },
                    now(start),
                );
                pending = true;
                next = Instant::now() + Duration::from_secs(35);
            }
            if pending && Instant::now() > next {
                panic!()
            }
            while let Some(transmit) = client.poll_transmit(now(start), &mut rng) {
                stream.send_packet(&transmit.data, transmit.quick_ack_token.is_some(), &mut rng);
            }
            if stream.has_outgoing() {
                socket.write_all(&stream.take_outgoing()).unwrap();
            }
            read_into(&mut socket, &mut stream);
            while let Some(incoming) = stream.next_incoming().unwrap() {
                match incoming {
                    Incoming::Packet(data) => client
                        .handle_packet(&data, now(start), &mut rng)
                        .expect("packet"),
                    Incoming::QuickAck(token) => {
                        client.handle_quick_ack(token, now(start));
                    }
                    _ => {}
                }
            }
            client.handle_timeout(now(start)).expect("timeout");
            while let Some(event) = client.poll_event() {
                match event {
                    RpcEvent::Update { body: msg }
                        if msg.windows(4).any(|w| w == 0x564fe691u32.to_le_bytes()) =>
                    {
                        if pending {
                            updated = true
                        } else {
                            next = Instant::now()
                        }
                    }
                    RpcEvent::Completed { body: reply, .. } => {
                        pending = false;
                        next = Instant::now();
                        if body == request {
                            let loom = matches!(
                                std::env::args().nth(1).as_deref(),
                                Some("--loom" | "--root")
                            );
                            if !loom && !history && !folders && !suggestions {
                                println!("LIST");
                            }
                            let mut list = Command::new(CLI)
                                .arg(if suggestions {
                                    "--suggestions"
                                } else if folders {
                                    "--folders"
                                } else if history {
                                    "--history"
                                } else if loom {
                                    "--loom"
                                } else {
                                    "--list"
                                })
                                .stdin(Stdio::piped())
                                .spawn()
                                .unwrap();
                            list.stdin.take().unwrap().write_all(&reply).unwrap();
                            assert!(list.wait().unwrap().success());
                            return;
                        }
                        match number(&reply) {
                            0x629f1980 => {
                                let token = &reply[9..9 + reply[8] as usize];
                                print!("QR ");
                                for b in token {
                                    print!("{b:02x}")
                                }
                                println!();
                                std::io::stdout().flush().unwrap();
                                body = export.clone();
                                let ttl = (number(&reply[4..]) as f64 - now(start).unix - offset)
                                    .clamp(1., 60.);
                                if !updated {
                                    next += Duration::from_secs_f64(ttl + 0.5)
                                }
                                updated = false;
                            }
                            0x068e9916 => {
                                dc_id = number(&reply[4..]) as i32;
                                body = 0x95ac5ce4u32.to_le_bytes().to_vec();
                                body.extend(&reply[8..]);
                                continue 'dc;
                            }
                            0x390d5c5e => {
                                save(dc_id, &key, salt);
                                eprintln!("Authorized");
                                body = request.to_vec();
                            }
                            _ => panic!(),
                        }
                    }
                    RpcEvent::Failed { code, message, .. } => {
                        eprintln!(
                            "RPC {code}: {}",
                            if message
                                .chars()
                                .all(|c| c.is_ascii_uppercase() || c == '_' || c.is_ascii_digit())
                            {
                                &message
                            } else {
                                "error"
                            }
                        );
                        std::process::exit(2)
                    }
                    _ => {}
                }
            }
        }
        panic!()
    }
    panic!()
}
