"""Original procedural station, weather and shop loops for the Hive simulation."""
from pathlib import Path
import numpy as np
import subprocess

root = Path(__file__).resolve().parents[1] / 'assets/tokyo/night'
root.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(108)
rate = 32000
tau = np.pi * 2

def time(seconds):
    return np.arange(int(rate * seconds)) / rate

def band(t, low, high):
    bins = np.fft.rfftfreq(len(t), 1 / rate)
    mask = np.exp(-(bins / high)**4) * (1 - np.exp(-(bins / low)**4))
    signal = np.fft.irfft(np.fft.rfft(rng.standard_normal(len(t))) * mask)
    return signal / signal.std()

def write(name, a):
    fade = np.linspace(0, 1, 200)
    a[:200] *= fade
    a[-200:] *= fade[::-1]
    audio = (a * 26000 / abs(a).max()).astype('<i2')
    subprocess.run(['ffmpeg','-v','error','-y','-f','s16le','-ar',str(rate),'-ac','1','-i','-',
                    '-c:a','libvorbis','-q:a','5',str(root / (name+'.ogg'))],input=audio.tobytes(),check=True)

def bell(t, f):
    return (np.sin(tau*f*t) + 0.32*np.sin(tau*2.002*f*t)+0.11*np.sin(tau*3.98*f*t))*np.exp(-t*3)*np.minimum(1,t*120)

t = time(5)
station = 0*t
for k, note in enumerate([4,9,11,16,14,9]):
    start = int(k*rate*0.31)
    station[start:] += bell(t[:-start or None], 330*2**(note/12))
write('station', station+0.19*np.roll(station,4900))
t = time(8)
write('express', np.sin(np.pi*t/8)**1.4*(band(t,28,133)+0.26*band(t,410,4600)
    +0.48*np.sin(tau*(320*t-2.7*t*t))+band(t,150,630)*np.exp(-30*(t%0.29))))
write('siren',np.sin(tau*435*t-33*np.cos(tau*t))*np.exp(-0.74*(t%4)))
t = time(16)
rain = band(t,230,6100)*0.14+band(t,45,470)*0.22
for i in range(1300):
    drop = time(0.08)
    j = rng.integers(len(t)-len(drop))
    rain[j:j+len(drop)] += bell(drop, rng.uniform(650,4700))*rng.uniform(0.08,0.54)*np.exp(-60*drop)
write('rain',rain)
music = 0*t
for j in range(64):
    span = time(0.25)
    f = 196 * 2**(([0,4,7,9,11,14,9,4,2,7,9,14,16,14,11,7][j%16]+[0,-3,2,-5][j//16])/12)
    music[j*8000:(j+1)*8000] = (bell(span,f)+0.43*bell(span,f*1.5)+0.64*bell(span,f/2))*np.minimum(1,(0.25-span)*30)
write('radio',music+0.3*np.roll(music,12000))
