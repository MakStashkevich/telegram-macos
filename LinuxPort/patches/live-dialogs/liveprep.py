from pathlib import Path
src=Path('crates/mtproto-core/examples/live_rpc.rs')
s=src.read_text().replace('use mtproto_core::tl::{Reader, Writer};','')
s=s.replace('let start = Instant::now();','''let mut request = [0u8;32];
    std::io::stdin().read_exact(&mut request).unwrap();
    let start = Instant::now();
    std::panic::set_hook(Box::new(|_|eprintln!("Transport failed")));
    eprintln!("Connecting to DC2");''').replace('TcpStream::connect(&address).expect("connect")','TcpStream::connect_timeout(&address.parse().unwrap(),Duration::from_secs(8)).unwrap_or_else(|e|{eprintln!("Connect: {}",e);std::process::exit(2)})')
s=s[:s.index('    println!("auth key')]+'''    eprintln!("Handshake completed");
'''+s[s.index('    let current = now(start);'):]
s=s.replace('layer: 230','layer: 240').replace('"macOS".into()', '"Linux".into()')
s=s[:s.index('    let requests =')]+'''    let requests = [(1u64,0x1fb33026u32),(2,0)];
    for (id,constructor) in requests {
'''+s[s.index('        client.send('):]
s=s.replace('body: writer.into_inner(),','body: if id==1 {constructor.to_le_bytes().to_vec()} else {request.to_vec()},').replace('other => println!("transport {other:?}"),','_ => {},')
s=s[:s.index('                RpcEvent::Completed')]+'''                RpcEvent::Completed { id, body, .. } => {
                    done+=1;
                    if id.0==2 {std::io::stdout().write_all(&body).unwrap();}
                    eprintln!("RPC {} answered",id.0);
                }
                RpcEvent::Failed { id, code, message, .. } => {
                    done+=1;
                    eprintln!("RPC {} failed: {} {}", id.0,code,message);
                }
                _ => {}
            }
        }
    }
    if done!=2 {eprintln!("RPC timeout");std::process::exit(3);}
}
'''
src.with_name('linux_dialogs.rs').write_text(s)
