// Render PSZ's SE_PLAYER_CHARGE (SEQARC_PLAYER, sequence 24) with the
// recovered native SDAT player. Convert the resulting WAV to Ogg Vorbis.
#include <psz/audio.hpp>
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <iterator>
#include <vector>

int main(int argc, char **argv) {
    if (argc != 3) return 2;
    std::ifstream in(argv[1], std::ios::binary);
    if (!in) return 2;
    psz::Bytes data((std::istreambuf_iterator<char>(in)), std::istreambuf_iterator<char>());
    psz::audio::SoundArchive archive(std::move(data));
    const auto infos = archive.sequences();
    psz::audio::SequencePlayer player(archive, 48000);
    player.play_effect(1, 24);
    constexpr uint32_t rate = 48000, frames = 48000;
    std::vector<float> samples(frames * 2);
    for (uint32_t at = 0; at < frames; at += 256)
        player.mix(samples.data() + at * 2, std::min<uint32_t>(256, frames - at));
    float peak = 0;
    for (float sample : samples) peak = std::max(peak, std::abs(sample));
    const float gain = peak > 0 ? std::min(1.0f, 0.9f / peak) : 1.0f;
    std::ofstream out(argv[2], std::ios::binary);
    auto u16 = [&](uint16_t n) { out.put(char(n)); out.put(char(n >> 8)); };
    auto u32 = [&](uint32_t n) { u16(uint16_t(n)); u16(uint16_t(n >> 16)); };
    out.write("RIFF", 4); u32(36 + frames * 4); out.write("WAVEfmt ", 8);
    u32(16); u16(1); u16(2); u32(rate); u32(rate * 4); u16(4); u16(16);
    out.write("data", 4); u32(frames * 4);
    for (float sample : samples) u16(uint16_t(int16_t(std::clamp(sample * gain, -1.0f, 1.0f) * 32767)));
    std::cout << "SE_PLAYER_CHARGE peak=" << peak << "\n";
}
