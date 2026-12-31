"""Measure the specific rejected diagonal screen band and produce lossless actual evidence.

Inputs in order: A/.33, B/rejected trial, C/corrected exact gameplay, then
the three matched diagnostic captures with directional shadows disabled.
The diagnostic light toggle does not ship. Crops and labels only, no retouch.
"""
from pathlib import Path
import json
import sys
import numpy as np
from PIL import Image,ImageDraw,ImageFont

def main(a,b,c,an,bn,cn,output):
    output.mkdir(parents=True,exist_ok=True)
    xs=np.arange(500,940)
    ys=np.rint(303+(xs-500)*.218).astype(int)
    def luma(p):
        img=Image.open(p).convert('RGB');assert img.size==(960,540)
        return np.asarray(img,dtype=np.float64).mean(axis=2)
    def contrast(img):
        def sample(off):return float(np.mean([np.mean(img[ys+off+j,xs]) for j in range(-4,5)]))
        return (sample(-22)+sample(22))/2-sample(0)
    records={}
    for label,on,off in zip(['baseline','rejected','corrected'],[a,b,c],[an,bn,cn]):
        image=luma(on);no_shadow=luma(off)
        records[label]={'actual_band_contrast_levels':contrast(image),
                        'isolated_shadow_band_contrast_levels':contrast(image-no_shadow)}
    assert records['rejected']['actual_band_contrast_levels']>12.0
    assert abs(records['corrected']['actual_band_contrast_levels'])<=4.0
    assert abs(records['corrected']['isolated_shadow_band_contrast_levels'])<=4.0
    assert abs(records['baseline']['actual_band_contrast_levels'])<=4.0
    box=(420,264,960,468)
    w=box[2]-box[0];h=box[3]-box[1];stride=h+36
    font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',18)
    canvas=Image.new('RGB',(w,stride*3),(13,20,28))
    draw=ImageDraw.Draw(canvas)
    for i,(path,caption) in enumerate(zip((a,b,c),('0.33 • Исходник','0.34 • Отклонённая проба','0.34 • Исправлено'))):
        draw.text((12,stride*i+6),caption,font=font,fill=(236,246,253))
        canvas.paste(Image.open(path).convert('RGB').crop(box),(0,stride*i+36))
    canvas.save(output/'Stage34_Wedge_Exact_Crop.png')
    result={'camera_image_size_px':[960,540],'actual_crop_xyxy_px':box,
            'screen_band':{'x_start':500,'x_end_inclusive':939,'formula':'round(303 + .218 * (x - 500))',
                           'half_width_px':4,'comparison_offsets_px':[-22,22]},'results':records,
            'corrected_gate':True,'light_toggle_diagnostic_only':True}
    (output/'wedge_diagnostic.json').write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps(result,indent=2))
if __name__=='__main__':
    main(*(Path(x).resolve() for x in sys.argv[1:8]))
