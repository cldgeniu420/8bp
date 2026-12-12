#include "DerUtils.h"

namespace crypto420 {

namespace {

int DecodeChar(char c) {
    if (c >= 'A' && c <= 'Z') return c - 'A';
    if (c >= 'a' && c <= 'z') return c - 'a' + 26;
    if (c >= '0' && c <= '9') return c - '0' + 52;
    if (c == '-' || c == '+') return 62;
    if (c == '_' || c == '/') return 63;
    return -1;
}

void AppendDerInteger(std::vector<uint8_t>& seq, const uint8_t* bytes, size_t len) {
    size_t start = 0;
    while (start + 1 < len && bytes[start] == 0x00) {
        ++start;
    }
    size_t sigLen = len - start;
    bool needsPad = (bytes[start] & 0x80) != 0;

    seq.push_back(0x02); // INTEGER tag
    seq.push_back(static_cast<uint8_t>(sigLen + (needsPad ? 1 : 0)));
    if (needsPad) seq.push_back(0x00);
    seq.insert(seq.end(), bytes + start, bytes + len);
}

} // namespace

bool Base64UrlDecode(const std::string& input, std::vector<uint8_t>& out) {
    out.clear();
    uint32_t val = 0;
    int valb = -8;
    for (char c : input) {
        if (c == '=' || c == ' ' || c == '\n' || c == '\r') continue;
        int d = DecodeChar(c);
        if (d < 0) return false;
        val = (val << 6) | static_cast<uint32_t>(d);
        valb += 6;
        if (valb >= 0) {
            out.push_back(static_cast<uint8_t>((val >> valb) & 0xFF));
            valb -= 8;
        }
    }
    return !out.empty();
}

bool RawP256SigToDER(const uint8_t* raw64, size_t len, std::vector<uint8_t>& outDer) {
    outDer.clear();
    if (!raw64 || len != 64) return false;

    std::vector<uint8_t> body;
    body.reserve(70);
    AppendDerInteger(body, raw64, 32);
    AppendDerInteger(body, raw64 + 32, 32);

    outDer.push_back(0x30); // SEQUENCE tag
    outDer.push_back(static_cast<uint8_t>(body.size()));
    outDer.insert(outDer.end(), body.begin(), body.end());
    return true;
}

} // namespace crypto420
