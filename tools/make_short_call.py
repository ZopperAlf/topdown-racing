"""Cuts "Hindernis!" out of "Hindernis links!" for obstacles in the middle of the road -> assets/sfx/voice_*hindernis_mitte.wav
Usage from the project folder: python tools/make_short_call.py   (run it again after tools/make_copilot.py)"""
import struct, wave

TAIL = .16 # s of radio noise behind the words, see tools/make_copilot.py
for source, name, word_end in [("hindernis_rechts", "hindernis_mitte", .395), ("dann_hindernis_links", "dann_hindernis_mitte", .535)]:
    w = wave.open("assets/sfx/voice_%s.wav" % source)
    rate, n = w.getframerate(), w.getnframes()
    x = list(struct.unpack("<%dh" % n, w.readframes(n)))
    cut, soft, tail = int(word_end * rate), int(.02 * rate), x[-int(TAIL * rate):]
    y = x[:cut] + tail
    for i in range(soft): # from the word into the noise without a click
        u = i / soft
        y[cut - soft + i] = round(x[cut - soft + i] * (1 - u) + tail[i] * u)
    y = y[:cut] + tail[soft:]
    with wave.open("assets/sfx/voice_%s.wav" % name, "wb") as out:
        out.setnchannels(1); out.setsampwidth(2); out.setframerate(rate)
        out.writeframes(struct.pack("<%dh" % len(y), *y))
    print(name, "%.2f s" % (len(y) / rate))
