"""Verify live port-forwards, Prometheus/Grafana data, RDS TLS, and durable PVCs.
Run from Project after a successful CI/CD cycle. Stores non-secret JSON evidence.
"""
import base64,datetime,json,socket,ssl,subprocess,time,urllib.parse,urllib.request
from pathlib import Path

out=Path('evidence/observability');out.mkdir(parents=True,exist_ok=True)
report={'started_utc':datetime.datetime.now(datetime.timezone.utc).isoformat(),'checks':{}}
processes=[]
log=(out/'port-forwards.log').open('w')

def command(*args):return subprocess.check_output(args,text=True)
def resource(namespace,kind,name):return json.loads(command('kubectl','-n',namespace,'get',kind,name,'-o','json'))
def check(key,value):
 report['checks'][key]=bool(value);(out/'verification.json').write_text(json.dumps(report,indent=2)+'\n')
 print(('PASS ' if value else 'FAIL ')+key,flush=True)
 if not value:raise AssertionError(key)
def forward(namespace,service,local,remote):
 p=subprocess.Popen(['kubectl','-n',namespace,'port-forward','svc/'+service,f'{local}:{remote}'],stdout=log,stderr=subprocess.STDOUT)
 processes.append(p)
 for attempt in range(60):
  try:
   with socket.create_connection(('127.0.0.1',local),timeout=1):return
  except OSError:time.sleep(1)
 raise RuntimeError('Port-forward unavailable: '+service)
def get(url,username=None,password=None):
 headers={}
 if username is not None:headers['Authorization']='Basic '+base64.b64encode(f'{username}:{password}'.encode()).decode()
 return json.loads(urllib.request.urlopen(urllib.request.Request(url,headers=headers),timeout=30).read())

try:
 forward('monitoring','monitoring-kube-prometheus-prometheus',19090,9090)
 forward('monitoring','grafana',13000,80)
 forward('argocd','argocd-server',18081,443)
 for attempt in range(60):
  up=get('http://127.0.0.1:19090/api/v1/query?'+urllib.parse.urlencode({'query':'up{namespace="final-project"}'}))
  values=up.get('data',{}).get('result',[])
  if len(values)>=2 and all(float(x['value'][1])==1 for x in values):break
  time.sleep(5)
 check('django_prometheus_targets_up',len(values)>=2 and all(float(x['value'][1])==1 for x in values))
 report['prometheus_up']=values
 metrics=get('http://127.0.0.1:19090/api/v1/query?'+urllib.parse.urlencode({'query':'sum(django_http_requests_total{namespace="final-project"})'}))
 check('django_metrics_contain_real_requests',bool(metrics['data']['result']) and float(metrics['data']['result'][0]['value'][1])>0)
 report['request_counter']=metrics['data']['result']
 targets=get('http://127.0.0.1:19090/api/v1/targets')['data']['activeTargets']
 report['targets']=[{'health':t['health'],'labels':t['labels'],'lastError':t['lastError']} for t in targets]
 check('node_exporter_and_kubelet_metrics',any('node-exporter' in t['labels'].get('job','') and t['health']=='up' for t in targets) and any(t['labels'].get('job')=='kubelet' and t['health']=='up' for t in targets))
 secret=resource('monitoring','secret','grafana-admin')['data'];username=base64.b64decode(secret['admin-user']).decode();password=base64.b64decode(secret['admin-password']).decode()
 health=get('http://127.0.0.1:13000/api/health');check('grafana_database_healthy',health['database']=='ok')
 dashboard=get('http://127.0.0.1:13000/api/dashboards/uid/django-final',username,password)
 check('grafana_django_dashboard_loaded',dashboard['dashboard']['title']=='Django DevOps Final' and len(dashboard['dashboard']['panels'])==4)
 source=get('http://127.0.0.1:13000/api/datasources/uid/prometheus/health',username,password)
 report['grafana']={'health':health,'dashboard_uid':dashboard['dashboard']['uid'],'datasource_health':source}
 check('grafana_queries_prometheus',source['status']=='OK')
 cert=base64.b64decode(resource('argocd','secret','argocd-secret')['data']['tls.crt']).decode()
 context=ssl.create_default_context(cadata=cert)
 with socket.create_connection(('127.0.0.1',18081),timeout=10) as sock:
  with context.wrap_socket(sock,server_hostname='argocd-server') as tls:
   tls.sendall(b'GET /healthz HTTP/1.1\r\nHost: argocd-server\r\nConnection: close\r\n\r\n')
   response=tls.recv(4096)
 check('argocd_tls_port_forward_verified',b' 200 ' in response.split(b'\r\n')[0])
 code="from django.db import connection; import json; c=connection.cursor(); c.execute('SELECT current_user, ssl FROM pg_stat_ssl WHERE pid = pg_backend_pid()'); print(json.dumps(c.fetchone()))"
 db=json.loads(command('kubectl','-n','final-project','exec','deployment/notes-django-app','-c','django','--','python','manage.py','shell','-c',code).strip().splitlines()[-1])
 report['database_connection']={'user':db[0],'tls':db[1]}
 check('django_uses_nonadmin_rds_user_with_tls',db==['djangoapp',True])
 pvcs=json.loads(command('kubectl','get','pvc','-A','-o','json'))['items']
 pvcs=[p for p in pvcs if p['metadata']['namespace'] in ['jenkins','monitoring']]
 check('all_four_gp3_pvcs_bound',len(pvcs)==4 and all(p['status']['phase']=='Bound' and p['spec']['storageClassName']=='gp3' for p in pvcs))
 report['persistent_volumes']=[]
 for pvc in pvcs:
  pv=json.loads(command('kubectl','get','pv',pvc['spec']['volumeName'],'-o','json'))
  report['persistent_volumes'].append({'namespace':pvc['metadata']['namespace'],'claim':pvc['metadata']['name'],'volume':pv['spec']['csi']['volumeHandle'],'reclaim_policy':pv['spec']['persistentVolumeReclaimPolicy']})
 report['success']=True;report['finished_utc']=datetime.datetime.now(datetime.timezone.utc).isoformat()
 (out/'verification.json').write_text(json.dumps(report,indent=2)+'\n')
 print('OBSERVABILITY_VERIFIED',flush=True)
finally:
 for p in processes:
  p.terminate();p.wait(timeout=10)
 log.close()
