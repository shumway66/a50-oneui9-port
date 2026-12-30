# Pure working time of SystemUI from a shade_trace.sh recording (waiting left out), and what else kept the CPU busy
import re,sys,collections as C
D=sys.argv[1]; P=int(open(D+'/pid').read().split()[0])
rx=re.compile(r"^\s*(.*)-(\d+)\s+(?:\(\s*[\d-]+\)\s+)?\[(\d+)\]\s+\S+\s+([\d.]+): (\w+): (.*)$"); sw=re.compile(r"prev_pid=(\d+) .*?next_pid=(\d+)")
run=None; cum=0.0; st=[]; R=C.defaultdict(list); t0=t1=None; busy=C.Counter(); last={}
nm={}
for l in open(D+'/trace.txt',errors='replace'):
    m=rx.match(l)
    if not m: continue
    tid,cpu,t,e,a=int(m[2]),int(m[3]),float(m[4]),m[5],m[6]; t0=t0 or t; t1=t
    if e=='sched_switch':
        s=sw.search(a)
        if not s: continue
        p,n=int(s[1]),int(s[2])
        if cpu in last and last[cpu][0]==p and p: busy[p]+=t-last[cpu][1]
        last[cpu]=(n,t); q=re.search(r'prev_comm=(.*?) prev_pid',a); nm[p]=q[1] if q else '?'
        if p==P and run is not None: cum+=t-run; run=None
        if n==P: run=t
    elif tid==P and e in('tracing_mark_write','print'):
        now=cum+(t-run if run else 0)
        if a.startswith('B|'): st.append((now,t,a.split('|',2)[2].strip() if a.count('|')>1 else '?'))
        elif a[:1]=='E' and st:
            c,w,n=st.pop(); R[re.sub(r'\d{2,}.*','#',n)].append((now-c,w))
def q(v,p): v=sorted(v); return v[min(len(v)-1,int(len(v)*p))]*1000
print('length %.0f s'%(t1-t0))
for k in('NSSL#updateChildren','traversal','animation','Compose:recompose'):
    v=[x[0] for x in R[k]]
    if v: print('%-22s n %4d  pure work: middle %.1f ms  90%% %.1f ms  total %.0f ms'%(k,len(v),q(v,.5),q(v,.9),1000*sum(v)))
v=[(w,c) for k in R if k.startswith('Choreographer#doFrame') for c,w in R[k]]; v.sort(); n=len(v)
print('frames',n); 
for i in range(4):
    p=[c for w,c in v[i*n//4:(i+1)*n//4]]; print('  quarter %d: middle %.1f ms, over 17 ms of work: %d of %d'%(i+1,q(p,.5),sum(x>.017 for x in p),len(p)))
print('busiest others:',', '.join('%s %.0f%%'%(nm.get(p,p),100*b/(t1-t0)) for p,b in busy.most_common(9)))
