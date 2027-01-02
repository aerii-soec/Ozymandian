import math

def wave(t, index, amplitude, frequency, phase):
    return amplitude * math.sin(2*math.pi*frequency*t-index*phase)

def validate(spec):
    duration=spec['duration']
    if not math.isfinite(duration) or duration<=0: raise ValueError('invalid duration')
    for bone, keys in spec['tracks'].items():
        last=-1
        for k in keys:
            t=k['time']; q=k['rotation']
            if not math.isfinite(t) or not last<t<=duration or t<0: raise ValueError('invalid key time: '+bone)
            if len(q)!=4 or not all(math.isfinite(v) for v in q) or abs(sum(v*v for v in q)-1)>0.001: raise ValueError('invalid quaternion: '+bone)
            last=t
    for m in spec.get('markers',[]):
        if not m['name'] or not 0<=m['time']<=duration: raise ValueError('invalid marker')
    return spec

def axial(bones,duration=2,amplitude=.25,frequency=1,phase=.6,fps=30):
    tracks={}
    for i,b in enumerate(bones):
        tracks[b]=[]
        for j in range(round(duration*fps)+1):
            t=min(j/fps,duration); a=wave(t,i,amplitude,frequency,phase)/2
            tracks[b].append({'time':t,'rotation':[math.cos(a),0,0,math.sin(a)]})
    return validate({'duration':duration,'tracks':tracks,'markers':[]})
