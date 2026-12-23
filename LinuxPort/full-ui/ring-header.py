"""Preserve the public struct layout while synchronizing producer and consumer."""
from pathlib import Path
src=Path('/src/submodules/telegram-ios/submodules/RingBuffer/PublicHeaders/RingBuffer/RingBuffer.h')
text=src.read_text().replace('#import <Foundation/Foundation.h>','#include <stdint.h>\n#include <stdbool.h>')
for op,name,cursor in [('+','add','head'),('-','sub','tail')]:
    text=text.replace(f'buffer->fillCount {op}= amount;',f'__atomic_fetch_{name}(&buffer->fillCount, amount, __ATOMIC_RELEASE);')
    text=text.replace(f'(buffer->{cursor} + amount)',f'((int64_t)buffer->{cursor} + amount)')
import re
text=re.sub(r'(?<!&)buffer->fillCount', '__atomic_load_n(&buffer->fillCount, __ATOMIC_ACQUIRE)',text)
text=text.replace('if ( space < len ) return false;', 'if (len < 0 || space < len || !src) return false;\n        if (!len) return true;')
assert text.count('__atomic_fetch_')==2 and text.count('__atomic_load_n')==4
print(text)
