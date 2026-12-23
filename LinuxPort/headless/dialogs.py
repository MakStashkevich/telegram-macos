import asyncio, getpass, logging, os, re, subprocess, sys
from pathlib import Path
import qrcode
from telethon import TelegramClient, errors, functions
from telethon.tl.tlobject import TLRequest

BIN = '/build/core-linux-deps/aarch64-unknown-linux-gnu/debug/LinuxDialogs'
SESSION = Path('/work/loom-private/dialogs')
logging.disable(logging.CRITICAL)

class Request(TLRequest):
    def __init__(self, data):
        self.data = data

    def _bytes(self):
        return self.data

class Layer(functions.InvokeWithLayerRequest):
    @staticmethod
    def read_result(reader):
        return reader.read()

async def swift_page(client):
    from copy import copy
    from telethon.network.mtprotosender import MTProtoSender
    session = client.session
    sender = MTProtoSender(session.auth_key, loggers=client._log, auto_reconnect=False)
    async def send(request):
        init = copy(client._init_request)
        init.query = request.query
        return await sender.send(Layer(request.layer, init))
    try:
        await sender.connect(client._connection(session.server_address, session.port,
                             session.dc_id, loggers=client._log))
        return await page(send)
    finally:
        await sender.disconnect()

async def page(send):
    proc = await asyncio.create_subprocess_exec(
        BIN, '--stdio', stdin=-1, stdout=-1, stderr=-1)
    try:
        payload = await asyncio.wait_for(proc.stdout.readexactly(32), 10)
        response = await asyncio.wait_for(send(Layer(240, Request(payload))), 45)
        _, err = await asyncio.wait_for(proc.communicate(response), 15)
        match = re.fullmatch(rb'Dialogs returned: (\d+)\s*', err)
        if proc.returncode or not match:
            raise ValueError('Swift decode')
        return int(match[1])
    finally:
        if proc.returncode is None:
            proc.kill()
            await proc.wait()

def status(value):
    with (SESSION.parent / 'progress').open('w' if value == 'starting' else 'a') as out:
        print(value,file=out)

async def login(client):
    if await client.is_user_authorized():
        return
    print('\033[?1049h', end='')
    try:
        qr = await client.qr_login()
        for _ in range(12):
            print('\033[2J\033[HНастройки → Устройства → Подключить устройство')
            code = qrcode.QRCode(border=4)
            code.add_data(qr.url)
            code.print_ascii(tty=True)
            status("qr")
            try:
                await qr.wait()
                return
            except asyncio.TimeoutError:
                await qr.recreate()
    except errors.SessionPasswordNeededError:
        print('\033[2J\033[H', end='')
        status("2fa")
        await client.sign_in(password=getpass.getpass('Облачный пароль Telegram: '))
        return
    finally:
        print('\033[?1049l', end='', flush=True)
    raise TimeoutError()

async def main():
    os.umask(0o077)
    file = Path(sys.argv[1])
    values = {}
    try:
        for line in file.read_text().splitlines():
            key, _, value = line.removeprefix('export ').partition('=')
            values[key.strip()] = value.strip().strip("'\"")
    finally:
        file.unlink()
    aid, secret = (values.get('TELEGRAM_API_'+k,'') for k in ('ID','HASH'))
    if not re.fullmatch('[1-9][0-9]{0,9}',aid) or not re.fullmatch('[a-fA-F0-9]{32}',secret):
        sys.exit('Заполни TELEGRAM_API_ID и TELEGRAM_API_HASH в telegram.env')
    SESSION.parent.mkdir(mode=0o700, exist_ok=True)
    status("starting")
    for check in (False, True):
        client = TelegramClient(str(SESSION),int(aid),secret,device_model='Loom Linux CLI',
                                system_version='Linux',receive_updates=not check)
        client.session.save_entities = False
        try:
            await client.connect()
            if not check:
                await login(client)
                continue
            if not await client.is_user_authorized():
                sys.exit('Повторный вход не удался')
            status("authorized")
            print('Сессия восстановлена после переподключения.')
            dialogs = await client.get_dialogs(limit=100)
            status(f'Telethon {len(dialogs)}')
            print('Telethon, первая страница:',len(dialogs))
            try:
                count = await swift_page(client)
                status(f'Swift {count}')
                print('LinuxDialogs, первая страница:',count)
            except Exception as exc:
                status('Swift '+type(exc).__name__)
                print('LinuxDialogs:', type(exc).__name__)
            for i, d in enumerate(dialogs,1):
                print(i,''.join(c for c in (d.name or '') if c.isprintable()))
        finally:
            await client.disconnect()

if __name__ == '__main__':
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        sys.exit(130)
    except Exception as exc:
        status(type(exc).__name__)
        sys.exit('Ошибка: '+type(exc).__name__)
