#pragma once
#include <cstdint>
#include <string>
#include <vector>

namespace crypto420 {

// Pure Base64URL decoder (handles missing '=' padding).
bool Base64UrlDecode(const std::string& input, std::vector<uint8_t>& out);

// Converts IEEE P1363 raw 64-byte ECDSA P-256 signature (r || s) produced by WebCrypto
// into ASN.1 DER SEQUENCE { INTEGER r, INTEGER s } required by Apple Security.framework.
bool RawP256SigToDER(const uint8_t* raw64, size_t len, std::vector<uint8_t>& outDer);

} // namespace crypto420
