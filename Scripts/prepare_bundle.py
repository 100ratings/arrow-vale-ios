#!/usr/bin/env python3
"""Create original app icons and metadata; no third-party assets."""
import math, pathlib, plistlib, struct, sys, zlib
app = pathlib.Path(sys.argv[1]); app.mkdir(parents=True, exist_ok=True)
info = {
 'CFBundleDevelopmentRegion':'pt-BR', 'CFBundleDisplayName':'Arrow Vale',
 'CFBundleExecutable':'ArrowVale', 'CFBundleIdentifier':'com.demianmax.arrowvale',
 'CFBundleInfoDictionaryVersion':'6.0', 'CFBundleName':'ArrowVale', 'CFBundlePackageType':'APPL',
 'CFBundleShortVersionString':'1.0', 'CFBundleVersion':'1', 'MinimumOSVersion':'16.0',
 'CFBundleSupportedPlatforms':['iPhoneOS'], 'LSRequiresIPhoneOS':True,'UIDeviceFamily':[1],
 'UIRequiresFullScreen':True,'UIStatusBarHidden':True, 'UIViewControllerBasedStatusBarAppearance':False,
 'UISupportedInterfaceOrientations':['UIInterfaceOrientationLandscapeLeft','UIInterfaceOrientationLandscapeRight'],
 'UILaunchScreen':{}, 'CFBundleIcons':{'CFBundlePrimaryIcon':{'CFBundleIconFiles':['AppIcon60x60'],'CFBundleIconName':'AppIcon'}}
}
with open(app/'Info.plist','wb') as f: plistlib.dump(info,f)
def png(path,n):
 def chunk(kind,data): return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data)&0xffffffff)
 def rgb(x,y):
  u=(x+0.5)/n*2-1; v=(y+0.5)/n*2-1
  b=(14+int(14*(1-v)/2),31+int(30*(1-v)/2),35+int(35*(1-v)/2)); r=math.hypot(u,v)
  if r<.70: b=(34,82,80)
  if .53<r<.59: b=(167,237,215)
  if .27<r<.33: b=(167,237,215)
  if r<.12: b=(255,196,88)
  # Stylized diagonal arrow: original geometric mark
  along=(u-v)/math.sqrt(2); across=(u+v)/math.sqrt(2)
  if -.57<along<.55 and abs(across)<.031: b=(255,211,121)
  if .38<along<.63 and abs(across)<(.63-along)*.68: b=(255,211,121)
  if -.67<along<-.46 and abs(across)<.10: b=(255,211,121)
  return bytes(b)
 data=b''.join(b'\x00'+b''.join(rgb(x,y) for x in range(n)) for y in range(n))
 path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',n,n,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(data,9))+chunk(b'IEND',b''))
for suffix,n in [('@2x',120),('@3x',180)]: png(app/f'AppIcon60x60{suffix}.png',n)
