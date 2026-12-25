from pathlib import Path
from PIL import Image,ImageDraw
from assemble import Fusion
from fusion_data import REPORT37
from study import font
def native_comparison(directory):
    rows=list(Fusion().catalog.items())
    cell=(368,191)
    # Opening the PNG at original size shows both sides at the same scale.
    sheet=Image.new('RGB',(cell[0]*5,cell[1]*20+60),'#f7f6f0')
    d=ImageDraw.Draw(sheet)
    d.text((12,9),'100 种原生虫   左 3.6 / 右 3.7     同一骨架单位、同一待机时刻（1.8 秒）',font=font(26,True),fill='#244339')
    for i,(key,row) in enumerate(rows):
        x=i%5*cell[0];y=i//5*cell[1]+60
        d.rectangle((x+1,y+1,x+cell[0]-2,y+cell[1]-2),fill='white',outline='#c9d2ca')
        d.text((x+8,y+4),key[-3:]+'  '+row['name'],font=font(15,True),fill='#244339')
        with Image.open(directory/(key[-3:]+'.png')) as src:
            left=src.crop((0,0,350,350));right=src.crop((350,0,700,350))
            boxes=[im.getbbox() for im in [left,right]]
            assert all(boxes),key
            box=(min(b[0] for b in boxes),min(b[1] for b in boxes),max(b[2] for b in boxes),max(b[3] for b in boxes))
            for j,img in enumerate([left,right]):
                img=img.crop(box)
                img.thumbnail((176,158),Image.Resampling.LANCZOS)
                sheet.paste(img,(x+j*182+(182-img.width)//2,y+25+(158-img.height)//2),img)
    sheet.save(REPORT37/'百种原生虫改层前后.png')
    return sheet
if __name__=='__main__':
    import argparse
    cli=argparse.ArgumentParser()
    cli.add_argument('captures',type=Path)
    native_comparison(cli.parse_args().captures)
