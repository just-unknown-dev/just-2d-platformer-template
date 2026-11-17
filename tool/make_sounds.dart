// Writes the game's sounds into assets/audio/: every one synthesised here,
// in the style of an old games console — pulse waves, a triangle bass, a
// noise drum — so the template carries no audio file nobody can make again.
//
//   dart run tool/make_sounds.dart
//
// 16-bit PCM WAV, which every platform's audio decodes. The effects are
// mono (a sound placed in the level is a point); the music is stereo. A
// loop ends exactly where it starts — its echoes and tails carry round from
// the end to the beginning — so it repeats without a click; a one-shot
// fades in and out over a few milliseconds. The same code always makes the
// same files.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

const _rate = 44100;
const _musicRate = 22050; // soft enough at half the rate, and half the size

void main() {
  Directory('assets/audio').createSync(recursive: true);
  _write('jump', [_jump()], peak: 0.45);
  _write('double_jump', [_doubleJump()], peak: 0.45);
  _write('land', [_land()], peak: 0.6);
  for (var i = 0; i < 3; i++) {
    _write('footstep_${i + 1}', [_footstep(i)], peak: 0.35);
  }
  _write('coin', [_coin()], peak: 0.5);
  _write('hurt', [_hurt()], peak: 0.6);
  _write('stomp', [_stomp()], peak: 0.6);
  _write('crumble', [_crumble()], peak: 0.6);
  _write('checkpoint', [_checkpoint()], peak: 0.55);
  _write('level_complete', [_fanfare()], peak: 0.6);
  _write('bounce', [_bounce()], peak: 0.6);
  _write('whirr', [_whirr()], peak: 0.5, loop: true);
  _write('music', _music(), rate: _musicRate, peak: 0.6, loop: true);
}

// ── The sounds ─────────────────────────────────────────────────────────────

/// A jump: a quarter-wide pulse sweeping up.
Float64List _jump() {
  final out = _buffer(0.18);
  _sweep(out, 0, 0.16, 260, 720, _Wave.pulse25, 0.004, 0.08);
  return out;
}

/// A jump in the air: two quicker, higher blips.
Float64List _doubleJump() {
  final out = _buffer(0.2);
  _sweep(out, 0, 0.06, 480, 900, _Wave.pulse25, 0.003, 0.04);
  _sweep(out, 0.06, 0.12, 700, 1400, _Wave.pulse25, 0.003, 0.06);
  return out;
}

/// Feet on the ground: a low thump and a puff of dust.
Float64List _land() {
  final r = math.Random(30);
  final out = _buffer(0.16);
  final dust = _lowPass(_noise(out.length, r), 700);
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    out[i] = math.sin(2 * math.pi * 90 * t * (1 - t * 2)) * math.exp(-t / 0.05) +
        dust[i] * _ar(t, 0.002, 0.035) * 0.9;
  }
  return out;
}

/// A step: a short tick of grit, each variant pitched a little apart.
Float64List _footstep(int variant) {
  final r = math.Random(40 + variant);
  final out = _buffer(0.07);
  final grit = _bandPass(_noise(out.length, r), 1500.0 + variant * 450, 1.4);
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    out[i] = grit[i] * _ar(t, 0.001, 0.014) * 1.5 +
        math.sin(2 * math.pi * (120 + variant * 15) * t) * math.exp(-t / 0.012) * 0.5;
  }
  return out;
}

/// The coin: B5 then E6, square and bright.
Float64List _coin() {
  final out = _buffer(0.45);
  _note(out, 0, 0.07, 987.77, _Wave.square, 0.002, 1.0, level: 0.8);
  _note(out, 0.07, 0.38, 1318.51, _Wave.square, 0.002, 0.18, level: 0.8);
  return out;
}

/// Hurt: a pulse falling and wobbling, and a crack of noise.
Float64List _hurt() {
  final r = math.Random(60);
  final out = _buffer(0.32);
  var phase = 0.0;
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    final hz = 620 * math.pow(150 / 620, t / 0.3) * (1 + 0.06 * math.sin(2 * math.pi * 22 * t));
    phase = (phase + hz / _rate) % 1;
    out[i] = _wave(_Wave.pulse25, phase, hz / _rate) * _ar(t, 0.003, 0.12) * 0.7 +
        (r.nextDouble() * 2 - 1) * _ar(t, 0.001, 0.02) * 0.5;
  }
  return out;
}

/// A stomp: a springy triangle bounce on a click.
Float64List _stomp() {
  final r = math.Random(70);
  final out = _buffer(0.22);
  _sweep(out, 0, 0.2, 170, 460, _Wave.triangle, 0.002, 0.09, level: 1.0);
  for (var i = 0; i < (0.01 * _rate).round(); i++) {
    out[i] += (r.nextDouble() * 2 - 1) * (1 - i / (0.01 * _rate)) * 0.6;
  }
  return out;
}

/// A platform giving way: crackling grit sliding down.
Float64List _crumble() {
  final r = math.Random(80);
  final out = _buffer(0.6);
  final noise = _noise(out.length, r);
  final band = _BandPass();
  var gate = 1.0;
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    // Crackle: the noise opens and shuts in little bursts.
    if (i % 441 == 0) gate = r.nextDouble() < 0.6 ? 1.0 : 0.25;
    final centre = 1300 * math.pow(250 / 1300, t / 0.6);
    out[i] = band.next(noise[i], centre.toDouble(), 1.8) * gate * _ar(t, 0.005, 0.22) * 1.6 +
        math.sin(2 * math.pi * 70 * t) * math.exp(-t / 0.08) * 0.4;
  }
  return out;
}

/// A checkpoint: G major up, on a triangle, ringing.
Float64List _checkpoint() {
  final out = _buffer(0.8);
  const notes = [783.99, 987.77, 1174.66, 1567.98];
  for (var n = 0; n < notes.length; n++) {
    _note(out, n * 0.07, 0.8 - n * 0.07, notes[n], _Wave.triangle, 0.003, 0.25, level: 0.7 + n * 0.1);
  }
  return out;
}

/// The level done: a short fanfare — up the C major chord, a turn, and a
/// held C over its bass.
Float64List _fanfare() {
  final out = _buffer(2.3);
  const step = 0.12;
  // (start in steps, length in steps, MIDI)
  const lead = [(0, 1, 72), (1, 1, 76), (2, 1, 79), (3, 2, 84), (5, 1, 79), (6, 1, 84), (7, 10, 88)];
  for (final (at, length, note) in lead) {
    _note(out, at * step, length * step + 0.05, _hz(note), _Wave.pulse25, 0.003, length * step * 0.8, level: 0.7);
  }
  // The held chord's third and fifth, and the bass.
  _note(out, 7 * step, 10 * step, _hz(79), _Wave.pulse12, 0.01, 0.8, level: 0.35);
  _note(out, 7 * step, 10 * step, _hz(76), _Wave.pulse12, 0.01, 0.8, level: 0.3);
  for (final (at, note) in [(0, 48), (3, 43), (7, 36)]) {
    _note(out, at * step, 3 * step + (at == 7 ? 7 * step : 0), _hz(note), _Wave.triangle, 0.004, 0.6, level: 0.9);
  }
  return out;
}

/// A ball against something: a short rubbery boink.
Float64List _bounce() {
  final out = _buffer(0.14);
  _sweep(out, 0, 0.13, 260, 150, _Wave.triangle, 0.001, 0.05, level: 1.0);
  return out;
}

/// Something spinning: a soft triangle hum and its octave, beating four
/// times a second. Every part makes whole cycles in the loop's 1.5 s.
Float64List _whirr() {
  const seconds = 1.5;
  final out = _buffer(seconds);
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate;
    final hum = _wave(_Wave.triangle, (196 * t) % 1, 0) * 0.6 + math.sin(2 * math.pi * 392 * t) * 0.3;
    final beat = 0.65 + 0.35 * math.sin(2 * math.pi * 4 * t);
    out[i] = hum * beat;
  }
  return out;
}

/// Sixteen seconds of bouncy chip music at 120 beats a minute: C, G, Am,
/// F, two bars each — a pulse lead with an echo, a triangle bass, a quiet
/// arpeggio, and noise drums — looping round.
List<Float64List> _music() {
  const beat = 0.5;
  const seconds = 16.0;
  final n = (seconds * _musicRate).round();
  final left = Float64List(n), right = Float64List(n);
  final r = math.Random(120);

  void add(Float64List into, int at, Float64List sound, double gain) {
    for (var i = 0; i < sound.length; i++) {
      into[(at + i) % n] += sound[i] * gain;
    }
  }

  int at(double beats) => (beats * beat * _musicRate).round();

  // The tune: (bar, beat in bar, length in beats, MIDI).
  const tune = [
    (0, 0.0, 1.0, 76), (0, 1.0, 0.5, 79), (0, 1.5, 0.5, 81), (0, 2.0, 1.0, 79), (0, 3.0, 1.0, 76),
    (1, 0.0, 1.0, 72), (1, 1.0, 0.5, 74), (1, 1.5, 0.5, 76), (1, 2.0, 2.0, 74),
    (2, 0.0, 1.0, 74), (2, 1.0, 0.5, 79), (2, 1.5, 0.5, 81), (2, 2.0, 1.0, 83), (2, 3.0, 1.0, 79),
    (3, 0.0, 1.0, 81), (3, 1.0, 0.5, 79), (3, 1.5, 0.5, 77), (3, 2.0, 2.0, 74),
    (4, 0.0, 1.0, 76), (4, 1.0, 0.5, 81), (4, 1.5, 0.5, 83), (4, 2.0, 1.0, 84), (4, 3.0, 1.0, 81),
    (5, 0.0, 1.0, 79), (5, 1.0, 0.5, 76), (5, 1.5, 0.5, 74), (5, 2.0, 2.0, 72),
    (6, 0.0, 1.0, 77), (6, 1.0, 0.5, 81), (6, 1.5, 0.5, 84), (6, 2.0, 1.0, 81), (6, 3.0, 1.0, 77),
    (7, 0.0, 1.0, 79), (7, 1.0, 0.5, 81), (7, 1.5, 0.5, 83), (7, 2.0, 1.5, 84),
  ];
  final lead = Float64List(n);
  for (final (bar, b, length, note) in tune) {
    final sound = _musicNote(_hz(note), length * beat * 0.92, _Wave.pulse25, release: 0.12);
    add(lead, at(bar * 4 + b), sound, 0.32);
  }
  // A dotted-eighth echo on the lead, twice round so it carries over the seam.
  final echo = at(0.75);
  final wet = Float64List(n);
  for (var pass = 0; pass < 2; pass++) {
    for (var i = 0; i < n; i++) {
      wet[i] = lead[i] + wet[(i - echo) % n] * 0.3;
    }
  }
  for (var i = 0; i < n; i++) {
    left[i] += lead[i] * 0.9 + (wet[i] - lead[i]) * 0.4;
    right[i] += lead[i] * 0.7 + (wet[i] - lead[i]) * 0.8;
  }

  // Chords, two bars each: the bass's root, and the arpeggio's notes.
  const chords = [
    (48, [60, 64, 67, 72]), // C
    (43, [59, 62, 67, 71]), // G
    (45, [60, 64, 69, 72]), // Am
    (41, [60, 65, 69, 72]), // F
  ];
  for (var c = 0; c < chords.length; c++) {
    final (root, notes) = chords[c];
    for (var e = 0; e < 16; e++) {
      // Bass: eighths, root and octave by turns.
      final bass = _musicNote(_hz(e.isEven ? root : root + 12), beat * 0.45, _Wave.triangle, release: 0.05);
      add(left, at(c * 8 + e * 0.5), bass, 0.55);
      add(right, at(c * 8 + e * 0.5), bass, 0.55);
      // Arpeggio: sixteenths, quiet, to the right.
      for (var s = 0; s < 2; s++) {
        final note = notes[(e * 2 + s) % notes.length] + 12;
        final arp = _musicNote(_hz(note), beat * 0.2, _Wave.pulse12, release: 0.04);
        add(right, at(c * 8 + e * 0.5 + s * 0.25), arp, 0.07);
        add(left, at(c * 8 + e * 0.5 + s * 0.25), arp, 0.03);
      }
    }
  }

  // Drums: a kick on one and three, a snare on two and four, hats between.
  for (var b = 0; b < 32; b++) {
    final kickOrSnare = b.isEven ? _kick() : _snare(r);
    add(left, at(b.toDouble()), kickOrSnare, b.isEven ? 0.5 : 0.3);
    add(right, at(b.toDouble()), kickOrSnare, b.isEven ? 0.5 : 0.3);
    final hat = _hat(r);
    add(left, at(b + 0.5), hat, 0.08);
    add(right, at(b + 0.5), hat, 0.12);
  }
  return [left, right];
}

// ── Instruments ────────────────────────────────────────────────────────────

/// One note of the music: [wave] at [hz] for [seconds], with a short
/// attack, a gentle decay to a sustain, and a [release].
Float64List _musicNote(double hz, double seconds, _Wave wave, {double release = 0.08}) {
  final out = Float64List(((seconds + release) * _musicRate).round());
  var phase = 0.0;
  final dt = hz / _musicRate;
  for (var i = 0; i < out.length; i++) {
    final t = i / _musicRate;
    final env = t < 0.004
        ? t / 0.004
        : t < seconds
        ? 0.6 + 0.4 * math.exp(-(t - 0.004) / 0.08)
        : (0.6 + 0.4 * math.exp(-(seconds - 0.004) / 0.08)) * math.max(0.0, 1 - (t - seconds) / release);
    out[i] = _wave(wave, phase, dt) * env;
    phase = (phase + dt) % 1;
  }
  return out;
}

Float64List _kick() {
  final out = Float64List((0.15 * _musicRate).round());
  var phase = 0.0;
  for (var i = 0; i < out.length; i++) {
    final t = i / _musicRate;
    phase += (150 * math.exp(-t / 0.03) + 45) / _musicRate;
    out[i] = math.sin(2 * math.pi * phase) * math.exp(-t / 0.05);
  }
  return out;
}

Float64List _snare(math.Random r) {
  final out = Float64List((0.12 * _musicRate).round());
  for (var i = 0; i < out.length; i++) {
    final t = i / _musicRate;
    out[i] = (r.nextDouble() * 2 - 1) * math.exp(-t / 0.04) + math.sin(2 * math.pi * 190 * t) * math.exp(-t / 0.03) * 0.5;
  }
  return out;
}

Float64List _hat(math.Random r) {
  final out = Float64List((0.04 * _musicRate).round());
  var last = 0.0;
  for (var i = 0; i < out.length; i++) {
    final t = i / _musicRate;
    final white = r.nextDouble() * 2 - 1;
    out[i] = (white - last) * math.exp(-t / 0.012); // a crude high-pass
    last = white;
  }
  return out;
}

// ── Building blocks ────────────────────────────────────────────────────────

enum _Wave { square, pulse25, pulse12, triangle }

/// [wave] at [phase] (0..1), band-limited for a pulse by PolyBLEP: [dt] is
/// the phase step a sample (frequency / rate), so the edges do not alias.
double _wave(_Wave wave, double phase, double dt) {
  switch (wave) {
    case _Wave.triangle:
      return 1 - 4 * (phase - 0.5).abs();
    case _Wave.square:
    case _Wave.pulse25:
    case _Wave.pulse12:
      final duty = switch (wave) {
        _Wave.square => 0.5,
        _Wave.pulse25 => 0.25,
        _ => 0.125,
      };
      var v = phase < duty ? 1.0 : -1.0;
      v += _blep(phase, dt);
      v -= _blep((phase - duty) % 1, dt);
      // Centred: a narrow pulse spends most of its time low, and that
      // offset would only thump as the sound starts and stops.
      return (v - (2 * duty - 1)) * 0.7;
  }
}

double _blep(double t, double dt) {
  if (dt <= 0) return 0;
  if (t < dt) {
    final x = t / dt;
    return x + x - x * x - 1;
  }
  if (t > 1 - dt) {
    final x = (t - 1) / dt;
    return x * x + x + x + 1;
  }
  return 0;
}

double _hz(int note) => 440 * math.pow(2, (note - 69) / 12).toDouble();

/// A note into [out] at [at] s, [seconds] long, its envelope rising over
/// [attack] and falling by e every [decay] s.
void _note(
  Float64List out,
  double at,
  double seconds,
  double hz,
  _Wave wave,
  double attack,
  double decay, {
  double level = 1,
}) {
  final start = (at * _rate).round();
  final end = math.min(out.length, start + (seconds * _rate).round());
  var phase = 0.0;
  final dt = hz / _rate;
  for (var i = start; i < end; i++) {
    final t = (i - start) / _rate;
    out[i] += _wave(wave, phase, dt) * _ar(t, attack, decay) * level;
    phase = (phase + dt) % 1;
  }
}

/// A tone gliding from [from] to [to] Hz (evenly in pitch) into [out].
void _sweep(
  Float64List out,
  double at,
  double seconds,
  double from,
  double to,
  _Wave wave,
  double attack,
  double decay, {
  double level = 0.8,
}) {
  final start = (at * _rate).round();
  final length = (seconds * _rate).round();
  var phase = 0.0;
  for (var i = 0; i < length && start + i < out.length; i++) {
    final t = i / _rate;
    final hz = from * math.pow(to / from, t / seconds);
    final dt = hz / _rate;
    out[start + i] += _wave(wave, phase, dt) * _ar(t, attack, decay) * level;
    phase = (phase + dt) % 1;
  }
}

Float64List _buffer(double seconds) => Float64List((seconds * _rate).round());

Float64List _noise(int length, math.Random r) =>
    Float64List.fromList(List.generate(length, (_) => r.nextDouble() * 2 - 1));

/// Attack then exponential release: 0 → 1 over [attack] s, then falling
/// by e every [release] s.
double _ar(double t, double attack, double release) =>
    t < attack ? t / attack : math.exp(-(t - attack) / release);

/// A one-pole low-pass at [hz].
Float64List _lowPass(Float64List input, double hz) {
  final k = 1 - math.exp(-2 * math.pi * hz / _rate);
  final out = Float64List(input.length);
  var y = 0.0;
  for (var i = 0; i < input.length; i++) {
    y += k * (input[i] - y);
    out[i] = y;
  }
  return out;
}

/// [input] through a band-pass at a fixed [hz].
Float64List _bandPass(Float64List input, double hz, double q) {
  final band = _BandPass();
  final out = Float64List(input.length);
  for (var i = 0; i < input.length; i++) {
    out[i] = band.next(input[i], hz, q);
  }
  return out;
}

/// A state-variable band-pass (Chamberlin), retunable sample by sample.
class _BandPass {
  double _low = 0, _band = 0;

  double next(double x, double hz, double q) {
    final f = 2 * math.sin(math.pi * math.min(hz, _rate / 6) / _rate);
    _low += f * _band;
    final high = x - _low - _band / q;
    _band += f * high;
    return _band;
  }
}

// ── WAV ────────────────────────────────────────────────────────────────────

/// Writes [channels] (one for mono) as assets/audio/[name].wav, scaled so
/// its loudest sample is [peak]. A sound that is not a [loop] fades in and
/// out over a few milliseconds, so it starts and stops without a click.
void _write(
  String name,
  List<Float64List> channels, {
  int rate = _rate,
  double peak = 0.8,
  bool loop = false,
}) {
  if (!loop) {
    final fadeIn = (0.002 * rate).round(), fadeOut = (0.01 * rate).round();
    for (final c in channels) {
      for (var i = 0; i < fadeIn && i < c.length; i++) {
        c[i] *= i / fadeIn;
      }
      for (var i = 0; i < fadeOut && i < c.length; i++) {
        c[c.length - 1 - i] *= i / fadeOut;
      }
    }
  }
  var max = 1e-9;
  for (final c in channels) {
    for (final v in c) {
      max = math.max(max, v.abs());
    }
  }
  final scale = peak / max;
  final frames = channels.first.length;
  final count = channels.length;
  final data = ByteData(44 + frames * count * 2);
  void text(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      data.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  text(0, 'RIFF');
  data.setUint32(4, 36 + frames * count * 2, Endian.little);
  text(8, 'WAVE');
  text(12, 'fmt ');
  data
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little) // PCM
    ..setUint16(22, count, Endian.little)
    ..setUint32(24, rate, Endian.little)
    ..setUint32(28, rate * count * 2, Endian.little)
    ..setUint16(32, count * 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  text(36, 'data');
  data.setUint32(40, frames * count * 2, Endian.little);
  var at = 44;
  for (var i = 0; i < frames; i++) {
    for (final c in channels) {
      final v = (c[i] * scale * 32767).round().clamp(-32768, 32767);
      data.setInt16(at, v, Endian.little);
      at += 2;
    }
  }
  final file = File('assets/audio/$name.wav')..writeAsBytesSync(data.buffer.asUint8List());
  final kind = count == 1 ? 'mono' : 'stereo';
  stdout.writeln('${file.path}: $kind, ${(frames / rate).toStringAsFixed(2)} s, ${file.lengthSync() ~/ 1024} KB');
}
