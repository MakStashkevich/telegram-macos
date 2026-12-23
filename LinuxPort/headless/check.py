import asyncio
import subprocess
from unittest.mock import AsyncMock, patch
from dialogs import BIN, login, page, errors

async def check():
    async def fixture(req):
        assert len(bytes(req)) == 40
        return subprocess.check_output([BIN, '--fixture'])
    assert await page(fixture) == 1
    client = AsyncMock()
    client.is_user_authorized.return_value = True
    await login(client)
    client.qr_login.assert_not_called()
    client.is_user_authorized.return_value = False
    qr = client.qr_login.return_value
    qr.url = 'test'
    qr.wait.side_effect = [asyncio.TimeoutError(), True]
    with patch('qrcode.QRCode.print_ascii'), patch('builtins.print'):
        await login(client)
        qr.recreate.assert_awaited_once()
        qr.wait.side_effect = errors.SessionPasswordNeededError(request=None)
        with patch('getpass.getpass',return_value='dummy'):
            await login(client)
        client.sign_in.assert_awaited_once_with(password='dummy')
    print('Swift fixture, authorized branch, QR refresh and 2FA mocks passed')
asyncio.run(check())
