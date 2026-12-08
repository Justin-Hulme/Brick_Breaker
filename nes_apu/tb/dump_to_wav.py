#!/usr/bin/env python3
"""
dump_to_wav.py
--------------
Converts the signed 16-bit PCM text dump produced by tb_audio_wav.vhd
into a playable .wav audio file at 49,170 Hz.
"""

import argparse
import os
import struct
import wave


DEFAULT_SAMPLE_RATE = 49170  # 25,174,966 Hz / 512


def convert_dump_to_wav(input_path: str, output_path: str, sample_rate: int = DEFAULT_SAMPLE_RATE):
    samples = []
    with open(input_path, "r", encoding="utf-8") as f:
        for line_num, line in enumerate(f, start=1):
            s = line.strip()
            if not s or s.startswith("#"):
                continue
            val = int(s)
            if val < -32768 or val > 32767:
                raise ValueError(f"Line {line_num}: sample {val} out of 16-bit signed range")
            samples.append(val)

    if not samples:
        raise RuntimeError(f"No samples found in {input_path}")

    pcm_bytes = struct.pack(f"<{len(samples)}h", *samples)

    with wave.open(output_path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        wf.writeframes(pcm_bytes)

    peak = max(abs(x) for x in samples)
    dc_avg = sum(samples) / len(samples)
    duration = len(samples) / float(sample_rate)

    print(f"Wrote {output_path}")
    print(f"  Samples:     {len(samples):,} @ {sample_rate} Hz ({duration:.2f} sec)")
    print(f"  Peak level:  {peak} / 32767 ({100.0 * peak / 32767.0:.1f}%)")
    print(f"  DC average:  {dc_avg:.2f}")


def main():
    script_dir = os.path.dirname(os.path.abspath(__file__))
    vhdl_dir = os.path.dirname(script_dir)

    parser = argparse.ArgumentParser(description="Convert VHDL I2S audio dump to WAV.")
    parser.add_argument(
        "-i", "--input",
        default=os.path.join(vhdl_dir, "vhdl_audio_dump.txt"),
        help="Input text dump from tb_audio_wav.vhd"
    )
    parser.add_argument(
        "-o", "--output",
        default=os.path.join(vhdl_dir, "vhdl_preview.wav"),
        help="Output WAV file path"
    )
    parser.add_argument(
        "-r", "--rate",
        type=int,
        default=DEFAULT_SAMPLE_RATE,
        help=f"Audio sample rate in Hz (default: {DEFAULT_SAMPLE_RATE})"
    )
    args = parser.parse_args()

    convert_dump_to_wav(args.input, args.output, args.rate)


if __name__ == "__main__":
    main()
