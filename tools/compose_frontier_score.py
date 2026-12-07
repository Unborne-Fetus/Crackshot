#!/usr/bin/env python3
"""Render original Western cues from written MIDI arrangements.

Requires Python 3, mido, FluidSynth, FFmpeg and TimGM6mb (or another GM bank).
No existing recordings are sampled. Run with --output audio/frontier_score
to replace the corresponding game files after reviewing the preview.
"""
from pathlib import Path
import argparse
import json
import math
import re
import subprocess
import tempfile
from mido import Message, MetaMessage, MidiFile, MidiTrack, bpm2tempo

PPQ = 480
MODES = {"major": (0,2,4,5,7,9,11), "minor": (0,2,3,5,7,8,10),
         "dorian": (0,2,3,5,7,9,10), "mixolydian": (0,2,4,5,7,9,10)}
# Melodic figures are chord-relative scale steps; 0,2,4 are chord tones.
# A dash denotes a rest. Durations are eighth notes; each row is one bar.
FIGURES = {
    "a": "0:2 1:1 2:1 4:2 2:2",
    "b": "2:2 3:1 4:1 2:2 0:2",
    "c": "4:3 3:1 2:2 0:2",
    "d": "0:4 2:2 -:2",
    "e": "2:1 1:1 0:2 2:2 4:2",
    "f": "4:2 2:2 0:3 -:1",
    "g": "0:2 2:2 4:3 -:1",
    "h": "2:3 1:1 2:2 0:2",
    "i": "0:3 1:1 2:2 4:2",
    "j": "4:2 5:1 4:1 2:2 0:2",
    "k": "2:2 -:2 0:2 2:2",
    "l": "4:4 2:2 0:2",
    "m": "0:2 2:1 1:1 0:2 -:2",
    "n": "2:3 3:1 4:2 2:2",
    "o": "4:2 -:2 2:2 0:2",
    "p": "0:6 -:2",
    "q": "0:2 2:2 4:2",
    "r": "4:2 3:1 2:1 0:2",
    "s": "2:3 1:1 0:2",
    "t": "0:3 2:1 4:2",
    "u": "4:3 2:1 0:2",
    "v": "0:4 -:2",
    "w": "-:2 0:2 2:1 1:1 0:2",
    "x": "4:1 3:1 2:2 0:4",
    "y": "0:4 4:2 2:2",
    "z": "2:2 4:1 5:1 4:2 -:2",
    "A": "0:1 0:1 2:2 4:4",
    "B": "-:1 4:3 2:2 0:2",
    "C": "2:2 2:2 4:2 0:2",
    "D": "4:6 2:2",
    "E": "0:1 2:1 4:2 2:2 -:2",
    "F": "0:1 2:1 4:2 0:2",
    "G": "4:2 2:2 -:2",
    "H": "0:6",
}
# title, tonic MIDI, mode, bpm, meter, lead, answer, guitar, A chords, A melody,
# B chords, B melody. All progressions and phrases are fixed, not randomized.
CUES = [
    ("meridian_daybreak",62,"major",82,4,56,60,24,
     [0,3,0,4,5,3,4,0],"agcbiehp",[5,2,3,0,1,3,4,0],"nkfgjbhp"),
    ("the_salt_wire",57,"dorian",96,4,22,26,25,
     [0,0,3,0,6,3,4,0],"mkeambfp",[3,6,0,0,3,1,4,0],"cjnkgmhp"),
    ("a_lantern_for_ghostlight",60,"minor",68,4,42,22,24,
     [0,5,2,6,0,3,4,0],"dlfhdmop",[5,6,0,2,5,3,4,0],"cgkldfhp"),
    ("copper_mile",64,"mixolydian",108,4,25,56,25,
     [0,3,0,6,0,3,4,0],"ieamgkfp",[3,0,6,3,1,3,4,0],"ngjbemhp"),
    ("under_the_water_tower",55,"minor",74,4,22,42,24,
     [0,3,0,6,5,3,4,0],"kmdocfhp",[2,6,0,5,3,0,4,0],"lgnkhmop"),
    ("ferrymans_waltz",60,"major",102,3,40,24,24,
     [0,4,5,3,0,1,4,0],"qrsqturv",[5,2,3,0,1,3,4,0],"ursqtqsv"),
    ("last_light_at_breakbeam",62,"minor",78,4,60,40,24,
     [0,5,6,0,3,5,4,0],"lbhpmgfp",[5,2,6,0,3,1,4,0],"ngjkdohp"),
    ("the_long_way_to_meridian",59,"dorian",88,4,22,56,25,
     [0,3,0,4,6,3,4,0],"gambiehp",[3,6,0,3,1,6,4,0],"jkncgmfp"),
    ("seven_miles_of_sun",65,"major",100,4,56,73,25,
     [0,3,4,0,5,3,4,0],"yagcwyfp",[5,3,1,4,0,3,4,0],"znbmxyhp"),
    ("the_widows_lantern",57,"minor",64,4,42,40,24,
     [0,5,3,6,0,5,4,0],"wdlyhfmp",[5,3,0,6,2,5,4,0],"kclwxyfp"),
    ("wire_over_arroyo",62,"mixolydian",112,4,26,22,25,
     [0,6,3,0,1,3,6,0],"zabegmfp",[3,6,0,4,3,6,4,0],"mwxjzbhp"),
    ("a_letter_from_abajo",60,"major",76,3,40,73,24,
     [0,5,3,4,0,1,4,0],"qtsuvrsv",[5,3,0,4,1,3,4,0],"tuqrsqsv"),
    ("the_fiddlers_fare",67,"mixolydian",116,4,40,24,25,
     [0,3,0,6,0,3,4,0],"ajzbxgfp",[6,3,0,3,1,6,4,0],"engwzbhp"),
    ("sunday_at_the_dry_well",55,"major",70,4,73,22,24,
     [0,3,5,4,0,1,4,0],"wyldhcfp",[5,3,1,4,0,5,4,0],"kmyxglhp"),
    ("coyote_at_the_switchback",57,"dorian",102,4,22,25,25,
     [0,0,3,6,0,3,4,0],"zkamxwfp",[3,4,0,6,3,1,4,0],"jbnzgchp"),
    ("three_coins_for_the_ferry",64,"minor",92,3,56,42,24,
     [0,5,6,0,3,5,4,0],"ursqtqsv",[5,3,0,6,2,5,4,0],"srqutqrv"),
    ("boots_on_the_boardwalk",60,"mixolydian",120,4,25,40,25,
     [0,3,0,6,0,3,4,0],"AECAezfp",[3,6,0,0,1,3,4,0],"BEjkAgfp"),
    ("the_hanging_valley",62,"minor",62,4,42,60,24,
     [0,5,2,6,3,5,4,0],"DwhdBClp",[5,3,6,0,2,5,4,0],"lDgwhohp"),
    ("crossing_the_alkali",57,"dorian",86,4,22,73,24,
     [0,3,0,6,4,3,4,0],"BimAkghp",[3,6,0,4,3,1,4,0],"DnECwmfp"),
    ("spurs_in_the_rain",64,"minor",80,4,26,42,25,
     [0,6,5,0,3,5,4,0],"wEBgDlmp",[5,6,0,3,2,5,4,0],"jCDwBfhp"),
    ("bell_at_san_lucero",65,"major",90,3,60,73,24,
     [0,3,5,4,0,3,4,0],"HtqFrGsv",[5,2,3,0,1,3,4,0],"FGrqtuHv"),
    ("noonday_stage",67,"major",126,4,40,56,25,
     [0,4,0,3,5,3,4,0],"AECAjBgp",[5,3,0,4,1,3,4,0],"zAExCbhp"),
    ("one_empty_saddle",57,"minor",66,4,73,42,24,
     [0,5,6,0,3,2,4,0],"dDwlBohp",[5,3,0,6,2,5,4,0],"DlCwdmfp"),
    ("judgment_at_shale_pass",59,"minor",92,4,60,56,25,
     [0,5,6,0,3,5,4,0],"ABDAECfp",[5,6,0,2,3,5,4,0],"CjBzDghp"),
    ("the_mesquite_dance",62,"mixolydian",118,3,24,40,25,
     [0,3,0,6,0,3,4,0],"FqFrGuHv",[3,6,0,4,1,3,4,0],"GFrqtsHv"),
    ("a_match_in_the_canyon",57,"dorian",94,4,26,22,25,
     [0,3,0,6,0,3,4,0],"kBzmACfp",[3,6,0,4,1,3,4,0],"wDExgohp"),
    ("prairie_post_at_midnight",60,"minor",60,4,42,73,24,
     [0,5,6,0,3,5,4,0],"Dkdwlhmp",[5,3,0,6,2,5,4,0],"BClDwohp"),
    ("home_by_the_north_star",65,"major",84,4,60,40,24,
     [0,3,5,4,0,1,4,0],"iagcyfhp",[5,3,0,4,1,3,4,0],"DngBlmfp"),
    ("iron_horse_overdrive",64,"mixolydian",132,4,26,56,25,
     [0,0,3,6,0,3,4,0],"AEzCjAgp",[3,6,0,3,1,6,4,0],"BAmECzfp"),
    ("switchback_express",57,"dorian",124,4,40,25,25,
     [0,3,0,6,3,0,4,0],"zACExjfp",[3,6,0,4,1,3,4,0],"CAmzgBhp"),
    ("headlamp_serenade",62,"major",108,4,22,26,25,
     [0,3,0,4,5,3,4,0],"BgiyAnfp",[5,3,1,4,0,3,4,0],"wlDgEChp"),
    ("red_dust_reckoning",59,"minor",118,4,60,56,25,
     [0,5,6,0,3,5,4,0],"CAEBjDfp",[5,6,0,2,3,5,4,0],"zBCADghp"),
    ("a_spur_in_the_dark",55,"minor",66,4,24,42,24,
     [0,5,3,6,0,5,4,0],"wkdBhlmp",[5,3,0,6,2,5,4,0],"DkCwohfp"),
]
STYLES = {
    "seven_miles_of_sun": "open",
    "the_widows_lantern": "sparse",
    "wire_over_arroyo": "offbeat",
    "a_letter_from_abajo": "waltz",
    "the_fiddlers_fare": "offbeat",
    "sunday_at_the_dry_well": "sparse",
    "coyote_at_the_switchback": "open",
    "three_coins_for_the_ferry": "waltz",
    "boots_on_the_boardwalk": "offbeat",
    "the_hanging_valley": "sparse",
    "crossing_the_alkali": "arpeggio",
    "spurs_in_the_rain": "tremolo",
    "bell_at_san_lucero": "waltz",
    "noonday_stage": "gallop",
    "one_empty_saddle": "sparse",
    "judgment_at_shale_pass": "open",
    "the_mesquite_dance": "waltz",
    "a_match_in_the_canyon": "offbeat",
    "prairie_post_at_midnight": "sparse",
    "home_by_the_north_star": "open",
    "iron_horse_overdrive": "gallop",
    "switchback_express": "gallop",
    "headlamp_serenade": "offbeat",
    "red_dust_reckoning": "tremolo",
    "a_spur_in_the_dark": "sparse",
}

def note_at(tonic, scale, degree):
    octave, step = divmod(degree, 7)
    return tonic + 12*octave + scale[step]

def near(note, anchor, low, high):
    options = [note+12*k for k in range(-5,6) if low <= note+12*k <= high]
    return min(options, key=lambda n: abs(n-anchor))

def figure(name, meter):
    result = [(None if p=="-" else int(p), int(d)) for p,d in
              (item.split(":") for item in FIGURES[name].split())]
    if sum(d for _,d in result) != meter*2:
        raise ValueError("phrase does not fill its bar")
    # Strong beats are chord tones or silence. Weak-beat passing notes
    # are allowed only when they resolve by a scale step.
    elapsed = 0
    for i, (degree,duration) in enumerate(result):
        if degree is not None and degree not in (0,2,4):
            strong = elapsed % 4 == 0 if meter==4 else elapsed == 0
            if strong or i+1 >= len(result):
                raise ValueError("unresolved non-chord tone: "+name)
            following = result[i+1][0]
            if following is None or abs(following-degree)>1:
                raise ValueError("non-chord tone must resolve by step: "+name)
        elapsed += duration
    return result

def arrange(cue, output):
    name,tonic,mode,bpm,meter,lead,answer,guitar,ac,am,bc,bm = cue
    scale = MODES[mode]
    # 4-bar intro, A, A with response, B, A reprise, four-bar cadence.
    bars = [(ac[i],None,"intro") for i in range(4)]
    for tag,chords,melody in [("A",ac,am),("A2",ac,am),("B",bc,bm),("A3",ac,am)]:
        bars += [(ch,fig,tag) for ch,fig in zip(chords,melody)]
    bars += [(3,None,"outro"),(4,None,"outro"),(0,None,"outro"),(0,None,"end")]
    assert len(ac)==len(am)==len(bc)==len(bm)==8 and len(bars)==40
    events = [[] for _ in range(6)]
    programs = [guitar,32,lead,answer,48]
    for ch,program in enumerate(programs):
        events[ch] += [(0,0,Message("program_change",channel=ch,program=program)),
                       (0,0,Message("control_change",channel=ch,control=10,value=[46,64,70,85,56][ch])),
                       (0,0,Message("control_change",channel=ch,control=91,value=[25,12,42,36,30][ch]))]
    # A separate GM percussion channel is reserved for energetic travel
    # cues. The softer ambient cues retain their acoustic space.
    percussion = name in ("iron_horse_overdrive","switchback_express","headlamp_serenade","red_dust_reckoning")
    def add(ch, start, length, pitch, velocity):
        assert 0 <= pitch <= 127 and length>0 and 0<=start
        begin=round(start*PPQ)
        finish=round((start+length)*PPQ)
        channel = 9 if ch==5 else ch
        events[ch].append((begin,2,Message("note_on",channel=channel,note=pitch,velocity=velocity)))
        events[ch].append((finish,1,Message("note_off",channel=channel,note=pitch,velocity=0)))
    style = STYLES.get(name,"arpeggio")
    last_melody = tonic+12
    for bar,(degree,fig,section) in enumerate(bars):
        at = bar*meter
        chord = [note_at(tonic,scale,degree+i) for i in (0,2,4)]
        root = near(chord[0],45,36,52)
        fifth = near(chord[2],root+5,36,55)
        bass_velocity = 57 if section in ("A2","B","A3") else 48
        add(1,at,meter*.45,root,bass_velocity)
        if section!="end":
            add(1,at+meter*.5,meter*.43,fifth,bass_velocity-6)
        # Spread the accompaniment into a playable arpeggio, not stacked
        # random tones. Each cue has its own meter, tempo and contour.
        voicing = [near(chord[0],57,48,65),near(chord[1],64,55,72),near(chord[2],69,60,76)]
        pattern = [0,1,2,1,0,2,1,2] if meter==4 else [0,1,2,1,2,1]
        if section=="end":
            for pitch in voicing:
                add(0,at,meter-.15,pitch,42)
        elif style=="sparse":
            add(0,at,.92,voicing[0],46)
            add(0,at+meter*.5,.88,voicing[1],43)
            add(0,at+meter*.5+.06,.82,voicing[2],40)
        elif style=="open":
            for beat in (0,2):
                for index,pitch in enumerate(voicing):
                    add(0,at+beat+index*.045,1.15,pitch,47-index*3)
            add(0,at+3.5,.42,voicing[2],38)
        elif style=="offbeat":
            add(0,at,.62,voicing[0],51)
            for beat in (1,3):
                for index,pitch in enumerate(voicing):
                    add(0,at+beat+.025*index,.36,pitch,47-index*2)
            add(0,at+2,.52,voicing[0],43)
        elif style=="tremolo":
            add(0,at,.80,voicing[0],43)
            for beat in range(1,meter):
                for i in range(4):
                    add(0,at+beat+i*.25,.20,voicing[1+i%2],38+(i==0)*6)
        elif style=="gallop":
            for beat in range(meter):
                add(0,at+beat,.38,voicing[0 if beat%2==0 else 1],52-beat)
                add(0,at+beat+.5,.19,voicing[2],43)
                add(0,at+beat+.75,.20,voicing[1],39)
        elif style=="waltz":
            add(0,at,.78,voicing[0],51)
            for beat in (1,2):
                for index,pitch in enumerate(voicing[1:]):
                    add(0,at+beat+index*.035,.66,pitch,44-index*3)
        else:
            for i,which in enumerate(pattern):
                add(0,at+i*.5,.44,voicing[which],50 if i%2==0 else 42)
        if section in ("B","A3","outro","end"):
            for k,p in enumerate(voicing[1:]):
                add(4,at+.06*k,meter-.17,p+12,37 if section!="end" else 30)
        if fig:
            pos=0.0
            for step,duration in figure(fig,meter):
                if step is not None:
                    p=near(note_at(tonic,scale,degree+step),last_melody,60,84)
                    last_melody=p
                    # Accents follow the authored phrase; sustained
                    # winds and strings connect, plucked leads leave air.
                    articulation = .84 if lead in (24,25,26) else .95
                    velocity = (72 if section!="A3" else 66) + (5 if pos==0 else 0) - (4 if bar%4==3 else 0)
                    add(2,at+pos,duration*.5*articulation,p,velocity)
                pos+=duration*.5
        if percussion and section not in ("intro","end"):
            # Restrained kick, brushed snare and closed hat mark meter
            # without overpowering the lead or creating tonal clashes.
            for beat in range(meter):
                if beat%2==0:
                    add(5,at+beat,.10,36,54)
                else:
                    add(5,at+beat,.10,38,47)
                if section in ("A2","B","A3"):
                    add(5,at+beat+.5,.08,42,34)
        # Responses enter in deliberate gaps and at phrase ends, with
        # consonant chord tones only; do not double the entire melody.
        if (section in ("intro","outro") or section=="A2" and bar%4==3):
            p=near(chord[2],67,60,78)
            add(3,at+meter*.5,meter*.40,p,52)
        if section=="end":
            add(3,at,meter-.1,near(chord[0],67,60,78),48)
    midi = MidiFile(ticks_per_beat=PPQ,type=1)
    conductor = MidiTrack()
    midi.tracks.append(conductor)
    conductor.append(MetaMessage("set_tempo",tempo=bpm2tempo(bpm)))
    conductor.append(MetaMessage("time_signature",numerator=meter,denominator=4))
    conductor.append(MetaMessage("track_name",name=name))
    for seq in events:
        track = MidiTrack()
        midi.tracks.append(track)
        previous=0
        for tick,order,message in sorted(seq,key=lambda e:(e[0],e[1])):
            track.append(message.copy(time=tick-previous))
            previous=tick
        track.append(MetaMessage("end_of_track",time=40*meter*PPQ+2*PPQ-previous))
    midi.save(output)
    return {"title":name,"key_midi":tonic,"mode":mode,"bpm":bpm,"meter":meter,
            "bars":len(bars),"accompaniment":style,"duration_seconds":round(40*meter*60/bpm,2),
            "notes":sum(1 for seq in events for _,_,m in seq if m.type=="note_on")}

# Preserve each arrangement and its dynamics. Apply only bounded static
# gain to the rendered recording, with room for overlapping music voices.
def render_gain_db(wav):
    measured=subprocess.run(["ffmpeg","-nostdin","-hide_banner","-i",str(wav),
                             "-af","loudnorm=I=-24:TP=-6:LRA=11:print_format=json",
                             "-f","null","-"],capture_output=True,text=True,check=True)
    stats=json.loads(re.findall(r"\{[^{}]*\}",measured.stderr,re.S)[-1])
    integrated=float(stats["input_i"])
    peak=float(stats["input_tp"])
    if not math.isfinite(integrated) or not math.isfinite(peak):
        raise ValueError("Invalid score loudness measurement")
    # Allow up to 10 dB correction, and reserve 0.5 dB for encoding overshoot.
    return min(10.0,-24.0-integrated,-6.5-peak)

def render(midi, bank, output):
    with tempfile.TemporaryDirectory() as tmp:
        wav=Path(tmp)/"score.wav"
        subprocess.run(["fluidsynth","-ni","-F",str(wav),"-r","44100","-g","0.55",
                        str(bank),str(midi)],check=True)
        subprocess.run(["ffmpeg","-nostdin","-v","error","-y","-i",str(wav),
                        "-af",f"volume={render_gain_db(wav):.3f}dB",
                        "-c:a","libvorbis","-q:a","5",str(output)],check=True)
        probe=json.loads(subprocess.check_output(["ffprobe","-v","error","-show_format",
                                                 "-of","json",str(output)],text=True))
        duration=float(probe["format"]["duration"])
        if not math.isfinite(duration) or duration < 60:
            raise ValueError("invalid render duration: "+str(output))
        return round(duration,2)

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output",type=Path,default=Path("score-preview"))
    parser.add_argument("--bank",type=Path,default=Path("/usr/share/sounds/sf2/TimGM6mb.sf2"))
    parser.add_argument("--midi-only",action="store_true")
    args=parser.parse_args()
    args.output.mkdir(parents=True,exist_ok=True)
    manifest=[]
    with tempfile.TemporaryDirectory() as tmp:
        for cue in CUES:
            name=cue[0]
            midi=(args.output if args.midi_only else Path(tmp))/(name+".mid")
            info=arrange(cue,midi)
            if not args.midi_only:
                info["render_seconds"]=render(midi,args.bank,args.output/(name+".ogg"))
            manifest.append(info)
    (args.output/"composition-manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
    print(json.dumps(manifest,indent=2))

if __name__=="__main__":
    main()
