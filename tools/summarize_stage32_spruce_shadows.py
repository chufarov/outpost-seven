"""Combine independent exact-pack capture, cutoff trial and ABBA evidence."""
from hashlib import sha256
from pathlib import Path
import json
import re
import statistics
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

BASE_HASH='0abc423eff1567545174efca9bc0e4d6eb0061e18fc9629b224edde74961b5b8'
TARGET_HASH='6cbbeba4ee889b7ef7f2a558e9bdd12eb309386a8d7d9fb2d99e71d369ab1363'


def raw(file):
    with Image.open(file) as im:
        assert im.size==(960,540) and im.format=='PNG',file
        return np.asarray(im.convert('RGB')).astype(np.float32)


def luminance(file):
    return raw(file) @ np.asarray([.2126,.7152,.0722],dtype=np.float32)


def metrics(trial):
    rows={}
    for view,roi in [('cabin',(13,365,745,530)),('road',(120,320,920,525))]:
        for q in (0,3):
            prefix=f'{view}_q{q}'
            x,y,xx,yy=roi
            a,b,n,r=[luminance(trial/f'{prefix}_{key}.png') for key in ('stable','a56','no_forest','repeat')]
            assert np.array_equal(a,r),prefix
            AA=(n-a)[y:yy,x:xx];BB=(n-b)[y:yy,x:xx]
            rows[prefix]={'roi_xyxy':roi,'stable_spruce_shading_luma_8bit':float(AA.mean()),
                          'trial_spruce_shading_luma_8bit':float(BB.mean()),
                          'reduction_pct':float((1-BB.mean()/AA.mean())*100),
                          'strong_shade_fraction_before':float((AA>10).mean()),
                          'strong_shade_fraction_after':float((BB>10).mean()),
                          'repeat_exact':True}
            assert 0<BB.mean()<AA.mean(),prefix
    return rows


def captures(render):
    counts={}
    for tag,digest in [('before',BASE_HASH),('after',TARGET_HASH)]:
        log=(render/(tag+'.log')).read_text()
        assert 'STAGE32_SHADER '+tag+' '+digest in log
        assert 'STAGE32_EXACT_CAPTURES 16 + one control' in log
        counts[tag]={}
        for name,draws,prims in re.findall(r'^STAGE32_CAPTURE (\S+) draws=(\d+)(?:\.0+)? primitives=(\d+)(?:\.0+)? shadow=true$',log,re.M):
            assert name.startswith(tag+'_')
            counts[tag][name.removeprefix(tag+'_')]=(int(draws),int(prims))
        assert len(counts[tag])==16
    assert counts['before']==counts['after']
    frames=render/'frames'
    evidence={}
    for name in sorted(counts['before']):
        imgs=[frames/(tag+'_'+name) for tag in ('before','after')]
        a,b=[luminance(img) for img in imgs]
        diff=b-a
        core=diff[365:530,13:745]
        evidence[name]={'draw_calls':counts['before'][name][0],'triangles':counts['before'][name][1],
                        'luma_mae_8bit':float(np.abs(diff).mean()),'cabin_foreground_luma_delta_8bit':float(core.mean()),
                        'sha256':[sha256(img.read_bytes()).hexdigest() for img in imgs]}
        if name.startswith('cabin_p4_q'):
            assert core.mean()>4.,(name,core.mean())
    off_a,off_b=[raw(frames/f'{tag}_control_no_sun.png')for tag in ('before','after')]
    delta=np.abs(off_a-off_b)
    assert delta.mean()<=.05,delta.mean()
    return evidence, {'pixel_equal':bool(np.array_equal(off_a,off_b)),'mean_abs_rgb_8bit':float(delta.mean()),
                      'fraction_any_channel_diff':float((delta>0).any(axis=2).mean())}


def performance(log):
    found={}
    for line in log.splitlines():
        if line.startswith('STAGE32_ABBA '):
            _,name,tag,idx,stats=line.split(' ',4)
            found.setdefault(name,[]).append((tag,int(idx),json.loads(stats)))
    assert len(found)==6
    result={}
    for case,rows in found.items():
        assert [x[0]for x in rows]==['A','B','B','A'],case
        assert all(r[2]['frames']==16 for r in rows),case
        load={(tag,i):(s['draws_p50'],s['primitives_p50']) for tag,i,s in rows}
        # In a fresh process the first A block may retain one warm-up draw.
        # Both candidate blocks must match the second A exactly; retain all rows.
        assert load['B',1]==load['B',2]==load['A',3],case
        assert max(abs(load['A',0][0]-load['A',3][0]),0)<=1,case
        assert abs(load['A',0][1]-load['A',3][1])<=52,case
        values={tag:statistics.mean(row['p50_ms'] for row_tag,_,row in rows if row_tag==tag) for tag in ('A','B')}
        result[case]={'before_ms':values['A'],'after_ms':values['B'],
                      'change_pct':(values['B']/values['A']-1.)*100,
                      'pass_10pct_budget':values['B']<=values['A']*1.10,
                      'rows':rows}
    return result


def sheet(render, output, phase, quality):
    frames=render/'frames'
    labels=(('ДО · 0.31','Исходные густые тени хвои'),('ПОСЛЕ · 0.32','Обычные тени сохранены, плотные полосы слабее'))
    canvas=Image.new('RGB',(1920,608),'white')
    d=ImageDraw.Draw(canvas)
    normal='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
    bold='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
    title=ImageFont.truetype(bold,24);sub=ImageFont.truetype(normal,16)
    for i,tag in enumerate(('before','after')):
        x=i*960
        with Image.open(frames/f'{tag}_cabin_p{phase}_q{quality}.png')as im:
            canvas.paste(im.convert('RGB'),(x,68))
        d.text((x+14,6),labels[i][0],font=title,fill='#142b41')
        d.text((x+14,38),labels[i][1]+' · Godot, одинаковая камера',font=sub,fill='#465b6b')
    canvas.save(output)


def main(root, dest):
    render=root/'render'
    dest.mkdir(parents=True,exist_ok=True)
    evidence,control=captures(render)
    report={'rendering':'Godot 4.8 GL Compatibility, Mesa llvmpipe LP2, 960x540, native GPU not tested',
            'capture_pairs':evidence,'visible_only_control':control,'proof_of_retained_shadows':metrics(root/'trial'/'frames'),
            'software_abba':performance((render/'bench.log').read_text())}
    (dest/'visual_metrics.json').write_text(json.dumps(report,ensure_ascii=False,indent=2))
    sheet(render,dest/'cabin_before_after_economy.png',4,0)
    sheet(render,dest/'cabin_before_after_ultra.png',4,3)
    print(json.dumps({k:v['change_pct']for k,v in report['software_abba'].items()},indent=2))
    assert all(v['pass_10pct_budget']for v in report['software_abba'].values()),'Software 10% budget exceeded'


if __name__=='__main__':
    main(*(Path(x).resolve() for x in sys.argv[1:3]))
