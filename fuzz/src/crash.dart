/// What the fuzz targets share: the input that failed, saved where the
/// paxel/gates `fuzz.yml` (stack `dart`) keeps it, as
/// `fuzz/artifacts/<target>/crash-<sha256>`, and a time-boxed run.
library;

import 'dart:convert';
import 'dart:io';

/// The seconds a target runs: its first argument, 10 without one.
int secondsFrom(List<String> arguments) =>
    arguments.isEmpty ? 10 : int.parse(arguments.first);

/// [text] as ASCII: every code unit above `~` as a `\uXXXX` escape. Meant for
/// JSON, where that escape is valid inside a string and nothing else is
/// beyond ASCII; it keeps a lone surrogate, which UTF-8 cannot.
String asciiEscaped(String text) {
  final out = StringBuffer();
  for (final unit in text.codeUnits) {
    if (unit > 0x7e) {
      out.write('\\u${unit.toRadixString(16).padLeft(4, '0')}');
    } else {
      out.writeCharCode(unit);
    }
  }
  return out.toString();
}

/// Writes [input] to `fuzz/artifacts/<target>/crash-<sha256>`, names it and
/// [problem] on stderr and sets the exit code to 1.
void saveCrash(String target, String input, Object problem) {
  final bytes = ascii.encode(asciiEscaped(input));
  final file = File('fuzz/artifacts/$target/crash-${sha256Hex(bytes)}')
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes);
  stderr.writeln('${file.path}: $problem');
  exitCode = 1;
}

const List<int> _k = [
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, //
  0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, //
  0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786, //
  0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da, //
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, //
  0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, //
  0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b, //
  0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070, //
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, //
  0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, //
  0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
];

int _rotr(int x, int n) => ((x >> n) | (x << (32 - n))) & 0xffffffff;

/// SHA-256 of [bytes] in hex (FIPS 180-4): the name of a saved crash, without
/// a package the app does not depend on.
String sha256Hex(List<int> bytes) {
  final h = [
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, //
    0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
  ];
  final bits = bytes.length * 8;
  final message = [...bytes, 0x80];
  while (message.length % 64 != 56) {
    message.add(0);
  }
  for (var shift = 56; shift >= 0; shift -= 8) {
    message.add((bits >> shift) & 0xff);
  }
  final w = List<int>.filled(64, 0);
  for (var chunk = 0; chunk < message.length; chunk += 64) {
    for (var i = 0; i < 16; i++) {
      final at = chunk + i * 4;
      w[i] =
          (message[at] << 24) |
          (message[at + 1] << 16) |
          (message[at + 2] << 8) |
          message[at + 3];
    }
    for (var i = 16; i < 64; i++) {
      final s0 = _rotr(w[i - 15], 7) ^ _rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
      final s1 = _rotr(w[i - 2], 17) ^ _rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
    }
    var [a, b, c, d, e, f, g, hh] = h;
    for (var i = 0; i < 64; i++) {
      final s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
      final ch = (e & f) ^ (~e & 0xffffffff & g);
      final t1 = (hh + s1 + ch + _k[i] + w[i]) & 0xffffffff;
      final s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
      final maj = (a & b) ^ (a & c) ^ (b & c);
      final t2 = (s0 + maj) & 0xffffffff;
      hh = g;
      g = f;
      f = e;
      e = (d + t1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (t1 + t2) & 0xffffffff;
    }
    final next = [a, b, c, d, e, f, g, hh];
    for (var i = 0; i < 8; i++) {
      h[i] = (h[i] + next[i]) & 0xffffffff;
    }
  }
  return h.map((x) => x.toRadixString(16).padLeft(8, '0')).join();
}
