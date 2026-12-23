"""Read bench.sh stdout. CPU time is summed across renderer threads."""
import sys,statistics
rows=[line.split() for line in sys.stdin if line.strip()]
for metric in ('switch','scroll'):
    reports=[]
    for mode in ('eager','lazy'):
        data=[list(map(float,r[3:])) for r in rows if r[0]==mode and r[2]==metric]
        if len(data)!=8:raise SystemExit('Incomplete benchmark')
        summary=[statistics.median(column) for column in zip(*data)]
        summary.append(100*sum(r[0] for r in data)/sum(r[1] for r in data))
        reports.append(summary)
        print(metric,mode,'CPU s / elapsed s / RSS MiB / PSS MiB / CPU %',*(round(v,3) for v in summary))
    print('Relative change %',*(round(100*(y/x-1),2) for x,y in zip(*reports)))
trace=[r for r in rows if r[0]=='weak']
if trace:print('Screen probes, alive, row probes, alive:',*trace[-1][2:])
