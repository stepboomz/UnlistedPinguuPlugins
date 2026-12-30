using System;
using System.Drawing;
using System.Text;
using System.Collections.Generic;
public class ThaiLabel {
  public static string Render(string text) {
    using (var b = new Bitmap(640,32))
    using (var g = Graphics.FromImage(b))
    using (var f = new Font("Leelawadee UI",17,FontStyle.Regular,GraphicsUnit.Pixel)) {
      g.Clear(Color.Black);
      g.TextRenderingHint=System.Drawing.Text.TextRenderingHint.AntiAliasGridFit;
      g.DrawString(text,f,Brushes.White,0,0);
      int width=(int)Math.Ceiling(g.MeasureString(text,f).Width)+4;
      if(width>=640) throw new Exception(text);
      var runs = new List<int[]>();
      int left=640,right=0;
      for(int y=0;y<32;y++){
        int start=-1;
        for(int x=0;x<width;x++){
          bool pixel=b.GetPixel(x,y).R>=100;
          if(pixel && start<0)start=x;
          if(pixel || start<0)continue;
          left=Math.Min(left,start); right=Math.Max(right,x);
          var last=runs.FindLast(r=>r[0]==start && r[2]==x-start && r[1]+r[3]==y);
          if(last!=null)last[3]++;
          else runs.Add(new int[]{start,y,x-start,1});
          start=-1;
        }
      }
      var s = new StringBuilder();
      foreach(var r in runs){
        int x=r[0]-left;
        foreach(int n in new int[]{x/64,x%64,r[1],r[2],r[3]}){
          if(n>=64)throw new Exception(text);
          s.Append((char)(n+40));
        }
      }
      return "{"+(right-left)+",\""+s.ToString().Replace("\\","\\\\")+"\"}";
    }
  }
}