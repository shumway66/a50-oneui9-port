# Put SecEffectGridProcessor.release() in ~/m12x/sm back to the original (from the untouched M12 APK).
import os,re,glob,zipfile,subprocess,tempfile
H=os.path.expanduser('~/m12x'); bs=glob.glob(os.path.expanduser('~/smali/baksmali*.jar'))[0]
T=os.path.join(H,'sm/com/samsung/android/camera/effect/SecEffectGridProcessor.smali')
z=zipfile.ZipFile(os.path.join(H,'SamsungCamera/SamsungCamera.apk')); orig=None
for n in z.namelist():
    if re.match(r'classes\d*\.dex$',n) and b'SecEffectGridProcessor;' in (d:=z.read(n)):
        w=tempfile.mkdtemp(); open(w+'/t.dex','wb').write(d)
        subprocess.run(['java','-jar',bs,'d',w+'/t.dex','-o',w+'/o','--classes','Lcom/samsung/android/camera/effect/SecEffectGridProcessor;'],check=True)
        orig=open(w+'/o/com/samsung/android/camera/effect/SecEffectGridProcessor.smali').read(); break
pat=r'\.method [^\n]*\brelease\(\)V\n.*?\.end method'
o=re.search(pat,orig,re.S).group(0); s=open(T).read()
s2=re.sub(pat,lambda m:o,s,count=1,flags=re.S); open(T,'w').write(s2)
print('restored release():'); print(o)
