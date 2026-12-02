# 06: Tap tempo

**What to build:** The user taps a tempo and the Metronome's BPM is set from the average interval of the last 4 taps. When they stop tapping, the tempo holds at the last tapped value; after a 2-second pause, the next tap starts a fresh average.

**Blocked by:** 05

**Status:** ready-for-agent

- [ ] BPM is the average interval of the last 4 taps, clamped to 30–300
- [ ] Stopping tapping leaves the tempo at the last tapped value
- [ ] After a 2-second pause, the next tap starts a fresh average (the old gap doesn't count)
- [ ] Tapping while the Metronome plays changes its tempo live
- [ ] Unit tests cover averaging, holding after a pause, and a fresh average after a pause
