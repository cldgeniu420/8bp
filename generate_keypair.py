#!/usr/bin/env python3
import base64
import json
from cryptography.hazmat.primitives.asymmetric import ec

def b64u(b: bytes) -> str:
    return base64.urlsafe_b64encode(b).rstrip(b"=").decode("ascii")

priv = ec.generate_private_key(ec.SECP256R1())
pub = priv.public_key().public_numbers()
d = priv.private_numbers().private_value.to_bytes(32, "big")
x = pub.x.to_bytes(32, "big")
y = pub.y.to_bytes(32, "big")
x963 = b"\x04" + x + y

print("=== Paste into src/LicenseCrypto.mm (kPublicKeyX963_8BP) ===")
print(", ".join(f"0x{b:02X}" for b in x963))
print("\n=== Paste into telegram_serverless_bot/tgcloud/lib/crypto_keys.js (PRIVATE_JWK) ===")
print(json.dumps({"kty": "EC", "crv": "P-256", "x": b64u(x), "y": b64u(y), "d": b64u(d), "ext": True}, indent=2))
