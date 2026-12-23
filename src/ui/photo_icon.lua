-- Icone do CV Hub: foto embutida em base64 (RGBA 96x96) desenhada com
-- EditableImage (API nativa do Roblox, funciona sem upload/host externo).
-- Se o jogo/executor nao suportar, mantem o texto "CV" de fallback.
local function cvhubApplyPhotoIcon(logoImg, logoText, floatImg, floatButton)
    if not logoImg or not floatImg then
        return false
    end
    local B64 = [==[
6Ojo/+np6f/q6ur/6urq/+np6f/q6ur/7Ozs/+zs7P/s7Oz/7e3t/+3t7f/u7u7/7u7u/+/v7//x8fH/8vLy//Pz8//09PT/9PT0//T09P/19fX/9fX1//X1
9f/09PT/8/Pz//Ly8v/v7+//7Ozs/+zs7P/q6ur/6enp/+fn5//l5eX/4uLi/+Li4v/g4OD/39/f/9zc3P/b29v/3t7e/9zc3P/Z2dn/29vb/93d3f/a2tr/
2dnZ/9nZ2f/a2tr/2dnZ/9nZ2f/Z2dn/2tra/9jY2P/W1tb/1tbW/9bW1v/Y2Nj/2dnZ/9nZ2f/Z2dn/2dnZ/9nZ2f/Z2dn/2dnZ/9nZ2f/a2tr/2tra/9ra
2v/d3d3/4ODg/+Tk5P/l5eX/5OTk/+Tk5P/q6ur/a2tr/y0tLf8+Pj7/SkpK/5iYmP/n5+f/2tra/9zc3P/c3Nz/3t7e/9/f3//e3t7/3t7e/9/f3//d3d3/
29vb/9vb2//a2tr/29vb/9zc3P/e3t7/5eXl/+bm5v/n5+f/5+fn/+bm5v/o6Oj/6enp/+np6f/q6ur/6urq/+vr6//r6+v/6+vr/+zs7P/t7e3/7u7u//Hx
8f/y8vL/8vLy//T09P/09PT/9PT0//T09P/29vb/9fX1//b29v/09PT/8vLy//Hx8f/w8PD/7+/v/+7u7v/r6+v/6enp/+jo6P/k5OT/4+Pj/+Li4v/j4+P/
4+Pj/9/f3//c3Nz/29vb/9vb2//a2tr/2dnZ/9nZ2f/Z2dn/2dnZ/9nZ2f/a2tr/2tra/9nZ2f/Y2Nj/2dnZ/9fX1//X19f/19fX/9jY2P/Z2dn/2dnZ/9jY
2P/Z2dn/2dnZ/9nZ2f/Z2dn/2dnZ/9vb2//e3t7/4eHh/+Tk5P/l5eX/4uLi/+zs7P/CwsL/RUVF/zU1Nf9GRkb/OTk5/6+vr//w8PD/5OTk/+Tk5P/i4uL/
4+Pj/+Pj4//i4uL/4+Pj/+Li4v/g4OD/39/f/97e3v/c3Nz/3d3d/93d3f/d3d3/5OTk/+Tk5P/k5OT/5OTk/+Xl5f/l5eX/5ubm/+bm5v/m5ub/5+fn/+fn
5//o6Oj/6enp/+rq6v/q6ur/7e3t/+3t7f/u7u7/7+/v//Dw8P/w8PD/8fHx//Hx8f/09PT/9PT0//X19f/29vb/9vb2//b29v/29vb/9vb2//b29v/19fX/
9fX1//Ly8v/w8PD/7e3t/+rq6v/p6en/4+Pj/+Li4v/h4eH/4eHh/+Dg4P/d3d3/3Nzc/9vb2//b29v/2tra/9ra2v/Z2dn/2dnZ/9ra2v/a2tr/2dnZ/9jY
2P/X19f/19fX/9nZ2f/b29v/4ODg/+Hh4f/b29v/2NjY/9nZ2f/Y2Nj/2NjY/9nZ2f/Z2dn/29vb/93d3f/g4OD/4eHh/+rq6v+AgID/Ly8v/ysrK/9ISEj/
NTU1/7u7u//u7u7/5+fn/+rq6v/r6+v/6+vr/+3t7f/u7u7/7u7u/+zs7P/o6Oj/5OTk/9zc3P/a2tr/29vb/9zc3P/c3Nz/5OTk/+Tk5P/j4+P/4+Pj/+Li
4v/i4uL/4+Pj/+Pj4//j4+P/4+Pj/+Tk5P/l5eX/5eXl/+fn5//o6Oj/6urq/+vr6//s7Oz/7Ozs/+zs7P/t7e3/7u7u/+/v7//w8PD/8fHx//Ly8v/z8/P/
9PT0//X19f/09PT/9fX1//X19f/39/f/+Pj4//f39//29vb/9PT0//Ly8v/s7Oz/6Ojo/+bm5v/l5eX/5eXl/+Pj4//j4+P/4ODg/9/f3//h4eH/4uLi/+Li
4v/h4eH/39/f/93d3f/b29v/3Nzc/9zc3P/e3t7/3t7e/97e3v/i4uL/7u7u/+vr6//g4OD/29vb/9ra2v/a2tr/29vb/9ra2v/b29v/3d3d/9zc3P/c3Nz/
4uLi/87Ozv9KSkr/MTEx/y8vL/9+fn7/UFBQ/8rKyv/o6Oj/4+Pj/+fn5//n5+f/5ubm/+jo6P/r6+v/7e3t/+3t7f/v7+//7Ozs/+jo6P/l5eX/4+Pj/+Li
4v/h4eH/5ubm/+Xl5f/l5eX/5eXl/+Xl5f/k5OT/4+Pj/+Pj4//j4+P/4+Pj/+Tk5P/j4+P/5OTk/+Xl5f/n5+f/6Ojo/+np6f/q6ur/6+vr/+vr6//q6ur/
6+vr/+zs7P/t7e3/7Ozs/+7u7v/v7+//7u7u//Dw8P/x8fH/8vLy//Pz8//19fX/9vb2//f39//29vb/9/f3//X19f/09PT/8/Pz//Dw8P/u7u7/7Ozs/+vr
6//s7Oz/7e3t/+zs7P/o6Oj/5ubm/+Xl5f/l5eX/5eXl/+Xl5f/m5ub/4+Pj/+Pj4//l5eX/5OTk/+Xl5f/s7Oz/8/Pz//T09P/x8fH/7Ozs/+jo6P/l5eX/
5OTk/+Pj4//i4uL/4eHh/93d3f/b29v/5+fn/5SUlP81NTX/PT09/0RERP+8vLz/R0dH/8/Pz//i4uL/3d3d/97e3v/e3t7/3t7e/+Dg4P/i4uL/5ubm/+jo
6P/q6ur/6enp/+jo6P/p6en/5eXl/+Hh4f/f39//5eXl/+Tk5P/l5eX/5ubm/+bm5v/l5eX/5eXl/+bm5v/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/m5ub/
5ubm/+fn5//o6Oj/6Ojo/+np6f/o6Oj/6urq/+rq6v/r6+v/6+vr/+vr6//r6+v/7e3t/+7u7v/v7+//7+/v//Dw8P/x8fH/8vLy//Pz8//09PT/9PT0//T0
9P/19fX/9fX1//X19f/z8/P/8fHx//Ly8v/09PT/9PT0//Ly8v/w8PD/7u7u/+3t7f/r6+v/7u7u//Hx8f/x8fH/7Ozs/+vr6//s7Oz/7+/v/+/v7//s7Oz/
8PDw//b29v/39/f/+Pj4//X19f/w8PD/7Ozs/+vr6//s7Oz/6enp/+jo6P/o6Oj/39/f/2FhYf8sLCz/Kysr/3h4eP/W1tb/Q0ND/9jY2P/d3d3/2dnZ/9ra
2v/a2tr/2tra/97e3v/h4eH/5ubm/+jo6P/m5ub/5OTk/+Tk5P/l5eX/5OTk/+Hh4f/i4uL/4+Pj/+Pj4//k5OT/4+Pj/+Pj4//k5OT/5OTk/+bm5v/m5ub/
5ubm/+bm5v/m5ub/5ubm/+bm5v/m5ub/5ubm/+fn5//o6Oj/6Ojo/+jo6P/o6Oj/6urq/+rq6v/q6ur/6urq/+rq6v/q6ur/6urq/+zs7P/s7Oz/7Ozs/+7u
7v/v7+//8PDw//Dw8P/w8PD/8PDw//Dw8P/w8PD/8PDw//Ly8v/z8/P/8/Pz//T09P/19fX/9fX1//T09P/09PT/8vLy//Hx8f/5+fn/+Pj4//Pz8//19fX/
8/Pz//Ly8v/z8/P/9PT0//Hx8f/v7+//7+/v//T09P/39/f/9/f3//b29v/19fX/8/Pz/+/v7//s7Oz/6enp/+fn5//x8fH/ra2t/zs7O/8+Pj7/MTEx/7+/
v//Nzc3/YmJi/+vr6//b29v/29vb/9vb2//b29v/3t7e/+Hh4f/j4+P/5+fn/+bm5v/h4eH/4eHh/+Hh4f/g4OD/4uLi/+Pj4//p6en/4+Pj/+Pj4//j4+P/
4+Pj/+Pj4//j4+P/5OTk/+Pj4//j4+P/4+Pj/+Xl5f/l5eX/5eXl/+Xl5f/m5ub/5ubm/+bm5v/n5+f/6Ojo/+jo6P/p6en/6enp/+np6f/p6en/6enp/+np
6f/q6ur/6enp/+vr6//s7Oz/7Ozs/+zs7P/u7u7/7+/v/+/v7//u7u7/7u7u/+7u7v/v7+//7+/v/+/v7//w8PD/8fHx//Hx8f/x8fH/8fHx//T09P/4+Pj/
///////////a2tr/5ubm//r6+v/x8fH/8vLy//Pz8//z8/P/8PDw/+/v7//w8PD/8vLy//X19f/29vb/9fX1//Ly8v/v7+//6+vr/+fn5//k5OT/4uLi/9/f
3//j4+P/cXFx/yYmJv8tLS3/W1tb//b29v+pqan/ampq//T09P/e3t7/4ODg/+Dg4P/g4OD/4uLi/+Tk5P/l5eX/5+fn/+Tk5P/i4uL/39/f/9/f3//f39//
4ODg/+Li4v/k5OT/4+Pj/+Pj4//j4+P/5OTk/+Tk5P/k5OT/5OTk/+Tk5P/k5OT/5OTk/+Tk5P/k5OT/5OTk/+bm5v/m5ub/5eXl/+Xl5f/n5+f/6Ojo/+jo
6P/o6Oj/6enp/+np6f/p6en/6enp/+np6f/p6en/6urq/+vr6//s7Oz/7Ozs/+3t7f/u7u7/7u7u/+/v7//v7+//7+/v//Dw8P/w8PD/8PDw//Dw8P/x8fH/
8PDw//Hx8f/7+/v/+Pj4/+zs7P/c3Nz/np6e/2tra/8xMTH/RERE/+Xl5f/y8vL/7u7u/+/v7//v7+//7+/v//Hx8f/z8/P/8/Pz//Pz8//z8/P/8fHx/+/v
7//v7+//7u7u/+zs7P/o6Oj/4ODg/+jo6P+9vb3/RUVF/zY2Nv8sLCz/m5ub//7+/v+Hh4f/aGho//Hx8f/e3t7/4eHh/+Hh4f/j4+P/4+Pj/+Tk5P/m5ub/
5ubm/+Xl5f/j4+P/4eHh/+Dg4P/c3Nz/2dnZ/9jY2P/b29v/5OTk/+Tk5P/j4+P/4+Pj/+Pj4//j4+P/4+Pj/+Pj4//k5OT/5OTk/+Tk5P/k5OT/5OTk/+Tk
5P/k5OT/5OTk/+Xl5f/m5ub/5ubm/+fn5//n5+f/5+fn/+jo6P/p6en/6enp/+np6f/q6ur/6urq/+vr6//s7Oz/7Ozs/+3t7f/u7u7/7u7u/+7u7v/v7+//
7+/v//Dw8P/x8fH/8/Pz//Pz8//y8vL/+fn5/+vr6/+5ubn/m5ub/39/f/97e3v/Li4u/x0dHf8sLCz/ERER/3x8fP/+/v7/6+vr/+7u7v/u7u7/7u7u//Dw
8P/y8vL/8/Pz//T09P/09PT/8vLy//Ly8v/09PT/9vb2//Dw8P/q6ur/5eXl//Ly8v98fHz/NjY2/z4+Pv9ERET/1tbW//f39/9tbW3/ampq//X19f/k5OT/
5eXl/+Xl5f/j4+P/4uLi/+Pj4//l5eX/5ubm/+Xl5f/j4+P/4eHh/93d3f/a2tr/19fX/9bW1v/W1tb/4uLi/+Li4v/j4+P/4+Pj/+Pj4//j4+P/4+Pj/+Pj
4//k5OT/5OTk/+Tk5P/k5OT/5OTk/+Tk5P/k5OT/5OTk/+Xl5f/l5eX/5ubm/+Xl5f/m5ub/5ubm/+bm5v/n5+f/6Ojo/+np6f/p6en/6enp/+np6f/q6ur/
6urq/+zs7P/t7e3/7e3t/+3t7f/t7e3/7+/v//Dw8P/x8fH/8/Pz//Hx8f//////39/f/2ZmZv9AQED/VlZW/01NTf9FRUX/NTU1/yYmJv8mJib/Jycn/0BA
QP/x8fH/9PT0//Ly8v/y8vL/8vLy//Ly8v/y8vL/9PT0//f39//39/f/9/f3//f39//4+Pj/9vb2//Ly8v/v7+//9fX1/9vb2/9LS0v/V1dX/yQkJP+BgYH/
/Pz8//f39/9AQED/h4eH///////y8vL/8vLy/+/v7//q6ur/5+fn/+bm5v/n5+f/5ubm/+Xl5f/i4uL/3t7e/9ra2v/Y2Nj/19fX/9fX1//W1tb/4uLi/+Li
4v/i4uL/4+Pj/+Pj4//j4+P/4+Pj/+Pj4//j4+P/4+Pj/+Pj4//k5OT/5eXl/+Xl5f/l5eX/5OTk/+Tk5P/l5eX/5eXl/+Xl5f/m5ub/5ubm/+bm5v/n5+f/
5+fn/+jo6P/o6Oj/6Ojo/+jo6P/q6ur/6urq/+vr6//s7Oz/7Ozs/+zs7P/s7Oz/7Ozs/+3t7f/u7u7/7e3t//j4+P/Gxsb/UVFR/0tLS/9ERET/S0tL/1RU
VP9DQ0P/KCgo/yUlJf8gICD/Kysr/y0tLf/b29v/+Pj4//Pz8//09PT/8/Pz//Pz8//z8/P/9PT0//f39//39/f/9/f3//f39//39/f/9vb2//b29v/09PT/
/////5WVlf9MTEz/n5+f/1paWv/Jycn//////8vLy/8hISH/pqam///////19fX/+Pj4//X19f/y8vL/7+/v/+3t7f/t7e3/7Ozs/+rq6v/m5ub/39/f/9ra
2v/W1tb/09PT/9LS0v/S0tL/4+Pj/+Pj4//i4uL/4uLi/+Li4v/i4uL/4+Pj/+Pj4//j4+P/4+Pj/+Pj4//j4+P/5OTk/+Tk5P/k5OT/5OTk/+Tk5P/l5eX/
5eXl/+Xl5f/l5eX/5eXl/+Xl5f/m5ub/5ubm/+jo6P/o6Oj/6enp/+np6f/o6Oj/6enp/+rq6v/q6ur/7Ozs/+3t7f/s7Oz/7Ozs/+7u7v/t7e3/7e3t//X1
9f9PT0//IiIi/ykpKf87Ozv/TExM/2NjY/8tLS3/Gxsb/yYmJv8mJib/JSUl/zAwMP/Y2Nj/8/Pz/+7u7v/v7+//8PDw//Hx8f/x8fH/8/Pz//X19f/29vb/
9vb2//b29v/29vb/9/f3//f39//6+vr/8fHx/1JSUv90dHT/nZ2d/4+Pj//09PT//////6mpqf8LCwv/d3d3///////19fX/+Pj4//f39//39/f/9/f3//X1
9f/y8vL/9PT0//X19f/w8PD/7u7u/+zs7P/m5ub/4uLi/97e3v/X19f/5eXl/+Xl5f/k5OT/4+Pj/+Li4v/i4uL/4+Pj/+Li4v/i4uL/4uLi/+Li4v/j4+P/
4+Pj/+Pj4//j4+P/4+Pj/+Pj4//j4+P/4+Pj/+Pj4//j4+P/5OTk/+Tk5P/j4+P/5OTk/+Xl5f/l5eX/5eXl/+bm5v/l5eX/5ubm/+jo6P/o6Oj/6enp/+np
6f/q6ur/6urq/+vr6//q6ur/+Pj4/6Kiov82Njb/Jycn/yMjI/8qKir/JSUl/xgYGP8ZGRn/IiIi/ywsLP8wMDD/Gxsb/zIyMv/h4eH/7u7u/+rq6v/q6ur/
6+vr/+zs7P/t7e3/7e3t/+/v7//w8PD/8PDw//Dw8P/x8fH/8PDw/+7u7v//////r6+v/zk5Of+UlJT/ioqK/7Kysv//////9/f3/2VlZf8FBQX/mZmZ////
///y8vL/9fX1//b29v/4+Pj/+Pj4//Pz8//w8PD/8vLy//T09P/y8vL/9PT0//b29v/39/f/9/f3//X19f/w8PD/4+Pj/+Tk5P/k5OT/5eXl/+Xl5f/l5eX/
5OTk/+Tk5P/j4+P/4+Pj/+Pj4//j4+P/4+Pj/+Pj4//j4+P/4uLi/+Hh4f/h4eH/4eHh/+Li4v/j4+P/4+Pj/+Pj4//j4+P/4+Pj/+Tk5P/k5OT/5OTk/+Tk
5P/k5OT/5OTk/+Xl5f/m5ub/5ubm/+fn5//o6Oj/5+fn/+bm5v/u7u7/zMzM/zg4OP8nJyf/JCQk/xoaGv8gICD/ICAg/ygoKP8iIiL/KCgo/y4uLv8yMjL/
HR0d/y8vL//g4OD/5ubm/+Li4v/k5OT/4+Pj/+Pj4//k5OT/4+Pj/+Tk5P/k5OT/5eXl/+Xl5f/l5eX/5OTk/+Xl5f/q6ur/ZWVl/zs7O/9fX1//cXFx/+Hh
4f/4+Pj/4ODg/yUlJf9ERET/7+/v//T09P/y8vL/8vLy//Pz8//19fX/8vLy/+/v7//v7+//8PDw//Ly8v/z8/P/8fHx//Hx8f/19fX/9/f3//j4+P/4+Pj/
4ODg/+Dg4P/h4eH/4uLi/+Pj4//j4+P/5OTk/+Xl5f/m5ub/5ubm/+bm5v/m5ub/5ubm/+Xl5f/l5eX/4+Pj/+Pj4//i4uL/4eHh/+Hh4f/h4eH/4eHh/+Hh
4f/i4uL/4uLi/+Pj4//j4+P/4uLi/+Pj4//k5OT/5eXl/+Tk5P/m5ub/5+fn/+fn5//n5+f/6Ojo/+Xl5f/x8fH/j4+P/zc3N/8jIyP/ICAg/xkZGf8bGxv/
HBwc/yYmJv8jIyP/KCgo/y0tLf8zMzP/KCgo/xUVFf/BwcH/8PDw/+Li4v/k5OT/5OTk/+Tk5P/l5eX/5OTk/+Hh4f/h4eH/3t7e/9zc3P/b29v/2tra/+vr
6/+srKz/HR0d/zIyMv8qKir/f39///z8/P/x8fH/19fX/x4eHv+EhIT//f39/+bm5v/r6+v/6enp/+jo6P/o6Oj/6Ojo/+jo6P/o6Oj/6urq/+/v7//09PT/
9fX1//Dw8P/v7+//7+/v//Ly8v/w8PD/4eHh/+Hh4f/h4eH/4ODg/+Dg4P/g4OD/4eHh/+Hh4f/i4uL/4+Pj/+Pj4//k5OT/4+Pj/+Tk5P/l5eX/5+fn/+fn
5//m5ub/5OTk/+Pj4//i4uL/4+Pj/+Pj4//i4uL/4uLi/+Hh4f/h4eH/4eHh/+Li4v/h4eH/4uLi/+Li4v/i4uL/4+Pj/+Tk5P/k5OT/4+Pj/+vr6//R0dH/
TExM/zo6Ov8dHR3/GBgY/xgYGP8ZGRn/Hh4e/y0tLf8mJib/ICAg/xcXF/82Njb/SUlJ/xkZGf9ycnL/8/Pz/+Pj4//g4OD/4ODg/+Dg4P/j4+P/5eXl/+jo
6P/q6ur/6Ojo/+np6f/p6en/4eHh//Ly8v+Kior/FBQU/x4eHv8YGBj/xMTE//Dw8P/y8vL/vb29/xUVFf+goKD//Pz8/+fn5//l5eX/4+Pj/+Pj4//i4uL/
4eHh/9/f3//g4OD/4eHh/+Pj4//m5ub/6enp/+np6f/m5ub/6enp/+rq6v/p6en/4uLi/+Pj4//j4+P/4eHh/+Hh4f/h4eH/4eHh/+Hh4f/h4eH/4ODg/+Dg
4P/g4OD/4ODg/+Dg4P/h4eH/4uLi/+Li4v/i4uL/5OTk/+Pj4//i4uL/5eXl/+bm5v/l5eX/5OTk/+Pj4//i4uL/4eHh/+Hh4f/h4eH/4eHh/+Hh4f/h4eH/
4uLi/+Hh4f/h4eH/4ODg//Dw8P+Tk5P/ISEh/y8vL/8dHR3/FxcX/xgYGP8cHBz/Gxsb/zExMf9BQUH/MTEx/y4uLv8eHh7/Nzc3/y8vL/8rKyv/aWlp/9fX
1//d3d3/2tra/9jY2P/Y2Nj/2dnZ/9vb2//d3d3/4eHh/+Pj4//l5eX/8fHx/+Hh4f9CQkL/KCgo/x4eHv9fX1//6+vr/+Tk5P/u7u7/mZmZ/xMTE/+zs7P/
7+/v/+Xl5f/k5OT/5eXl/+Tk5P/i4uL/4ODg/9/f3//f39//3d3d/9/f3//i4uL/4ODg/+Pj4//k5OT/5ubm/+jo6P/n5+f/4eHh/+Hh4f/h4eH/4eHh/+Li
4v/i4uL/4uLi/+Li4v/i4uL/4uLi/+Li4v/i4uL/4uLi/+Li4v/i4uL/4eHh/+Hh4f/h4eH/4uLi/+Hh4f/i4uL/4uLi/+Li4v/j4+P/5OTk/+Tk5P/k5OT/
5OTk/+Tk5P/k5OT/5OTk/+Li4v/i4uL/4uLi/+Li4v/h4eH/39/f//Hx8f97e3v/FxcX/ykpKf8lJSX/Ghoa/xYWFv8ZGRn/Li4u/zIyMv9WVlb/Pj4+/yUl
Jf8qKir/NTU1/zMzM/8xMTH/QUFB/9bW1v/l5eX/4ODg/9/f3//d3d3/29vb/9ra2v/a2tr/29vb/9/f3//o6Oj/o6Oj/0lJSf8nJyf/KCgo/0lJSf/c3Nz/
5eXl/+Dg4P/v7+//dHR0/xgYGP/ExMT/4+Pj/9fX1//a2tr/2tra/9ra2v/Z2dn/2NjY/9jY2P/X19f/19fX/9nZ2f/a2tr/2dnZ/9ra2v/a2tr/3d3d/+Dg
4P/i4uL/4uLi/+Pj4//k5OT/5OTk/+Tk5P/j4+P/5OTk/+Tk5P/i4uL/4eHh/+Li4v/i4uL/4+Pj/+Pj4//j4+P/4+Pj/+Pj4//j4+P/4+Pj/+Pj4//i4uL/
4uLi/+Li4v/j4+P/4+Pj/+Pj4//k5OT/5eXl/+Xl5f/k5OT/5OTk/+Tk5P/j4+P/4+Pj/+Pj4//k5OT/5+fn//Pz8/+Pj4//EBAQ/yEhIf8hISH/HR0d/xkZ
Gf8VFRX/JiYm/zExMf8rKyv/S0tL/yEhIf8hISH/LS0t/zQ0NP8oKCj/mZmZ//Dw8P/g4OD/4uLi/+Tk5P/k5OT/4uLi/+Hh4f/f39//3d3d/9zc3P/h4eH/
x8fH/0RERP8kJCT/HR0d/19fX//FxcX/6urq/+Pj4//s7Oz/TU1N/yQkJP/Pz8//3t7e/9fX1//W1tb/19fX/9jY2P/X19f/1dXV/9TU1P/W1tb/1tbW/9fX
1//X19f/19fX/9fX1//X19f/2NjY/9ra2v/c3Nz/39/f/+Dg4P/h4eH/4+Pj/+Tk5P/l5eX/5ubm/+fn5//o6Oj/6Ojo/+jo6P/n5+f/5ubm/+bm5v/l5eX/
5eXl/+Xl5f/m5ub/5eXl/+Pj4//k5OT/5OTk/+Tk5P/k5OT/5OTk/+Pj4//k5OT/5OTk/+Tk5P/l5eX/5OTk/+Xl5f/k5OT/5eXl/+Pj4//u7u7/oKCg/8/P
z/+bm5v/ICAg/xwcHP8eHh7/ISEh/xUVFf8YGBj/GBgY/xoaGv8TExP/ICAg/zMzM/8hISH/NjY2/zw8PP89PT3/0tLS/+Xl5f/e3t7/3t7e/9/f3//f39//
3d3d/93d3f/c3Nz/29vb/9nZ2f/h4eH/xcXF/zk5Of8nJyf/Hx8f/yIiIv+2trb/6urq/+np6f/c3Nz/KCgo/zo6Ov/T09P/1NTU/9fX1//a2tr/3Nzc/9zc
3P/Z2dn/19fX/9fX1//X19f/2NjY/9fX1//V1dX/2dnZ/9vb2//Z2dn/2tra/9zc3P/b29v/3d3d/97e3v/e3t7/3t7e/97e3v/f39//4eHh/+Li4v/k5OT/
5ubm/+fn5//o6Oj/6enp/+vr6//r6+v/6urq/+rq6v/r6+v/6enp/+np6f/o6Oj/5+fn/+fn5//n5+f/6Ojo/+fn5//m5ub/5+fn/+np6f/p6en/6enp/+jo
6P/o6Oj/5OTk//f39/+0tLT/UlJS//Dw8P/Dw8P/NDQ0/yIiIv8aGhr/GRkZ/xcXF/8VFRX/GBgY/x0dHf8XFxf/Hx8f/1NTU/9ERET/Jycn/y4uLv89PT3/
2dnZ/+Xl5f/h4eH/4uLi/+Hh4f/h4eH/3t7e/9vb2//c3Nz/2dnZ/9XV1f/j4+P/dXV1/yUlJf8mJib/Gxsb/y0tLf/Dw8P/5+fn/+np6f+9vb3/ERER/1JS
Uv/j4+P/29vb/+Dg4P/d3d3/3Nzc/9bW1v/U1NT/1dXV/9fX1//X19f/2dnZ/93d3f/Y2Nj/1NTU/9TU1P/V1dX/1tbW/9fX1//X19f/3d3d/93d3f/d3d3/
3Nzc/93d3f/e3t7/3t7e/93d3f/d3d3/3t7e/9/f3//g4OD/4ODg/+Li4v/k5OT/5ubm/+jo6P/p6en/6+vr/+rq6v/r6+v/7Ozs/+zs7P/t7e3/7e3t/+3t
7f/s7Oz/7Ozs/+3t7f/t7e3/7+/v//Dw8P/x8fH/+fn5/9PT0/9SUlL/UFBQ//Pz8//Ly8v/JiYm/ycnJ/8bGxv/FBQU/xYWFv8WFhb/FxcX/xQUFP8ZGRn/
JCQk/ykpKf8wMDD/IiIi/xcXF/8/Pz//2dnZ/97e3v/d3d3/4ODg/+Hh4f/e3t7/39/f/93d3f/a2tr/2NjY/+Dg4P/Ly8v/MzMz/yUlJf8cHBz/IiIi/yEh
If8yMjL/ubm5//T09P+QkJD/BQUF/2xsbP/p6en/2NjY/9nZ2f/U1NT/0dHR/9PT0//T09P/0tLS/9HR0f/R0dH/0tLS/9jY2P/Y2Nj/1tbW/9LS0v/R0dH/
0dHR/9TU1P/W1tb/3d3d/97e3v/c3Nz/3Nzc/9zc3P/c3Nz/3d3d/93d3f/e3t7/3t7e/97e3v/e3t7/3d3d/93d3f/f39//39/f/9/f3//f39//4ODg/+Pj
4//j4+P/5eXl/+fn5//p6en/6urq/+zs7P/t7e3/7u7u/+/v7//v7+//8PDw//Hx8f/w8PD//////7i4uP8jIyP/MTEx/5SUlP+0tLT/Gxsb/yAgIP8XFxf/
FhYW/xUVFf8UFBT/FRUV/xYWFv8VFRX/FRUV/xISEv8TExP/Gxsb/xEREf9eXl7/4uLi/9bW1v/Y2Nj/3d3d/9/f3//a2tr/29vb/9/f3//d3d3/2tra/+3t
7f+Li4v/Gxsb/yIiIv8bGxv/JSUl/ygoKP8iIiL/JiYm/8DAwP9xcXH/AQEB/4GBgf/g4OD/0dHR/9fX1//X19f/1dXV/9XV1f/X19f/1dXV/9PT0//T09P/
09PT/9PT0//Q0ND/0dHR/9PT0//R0dH/0dHR/9PT0//T09P/3Nzc/93d3f/d3d3/3d3d/93d3f/d3d3/3d3d/97e3v/d3d3/3d3d/93d3f/e3t7/39/f/97e
3v/e3t7/39/f/97e3v/e3t7/3d3d/93d3f/c3Nz/3d3d/97e3v/f39//4ODg/+Li4v/l5eX/5ubm/+np6f/r6+v/7Ozs/+7u7v/t7e3/+/v7/7y8vP8XFxf/
MjIy/21tbf+kpKT/MDAw/yAgIP8bGxv/FxcX/xYWFv8VFRX/FBQU/xcXF/8XFxf/FBQU/xYWFv8aGhr/Hh4e/xISEv+enp7/8/Pz/+Hh4f/l5eX/5eXl/+Li
4v/h4eH/2tra/9bW1v/i4uL/7Ozs/9/f3/89PT3/JSUl/x0dHf8cHBz/ISEh/yEhIf8pKSn/HR0d/y0tLf8zMzP/Dg4O/5SUlP/e3t7/1tbW/9nZ2f/Y2Nj/
1dXV/9PT0//S0tL/09PT/9bW1v/Z2dn/2dnZ/9fX1//U1NT/1dXV/9PT0//S0tL/0dHR/9HR0f/Q0ND/3d3d/97e3v/d3d3/3t7e/93d3f/e3t7/39/f/97e
3v/d3d3/3t7e/93d3f/e3t7/39/f/9/f3//g4OD/4eHh/+Hh4f/i4uL/4uLi/+Dg4P/h4eH/4eHh/+Hh4f/g4OD/39/f/9/f3//g4OD/4eHh/+Li4v/k5OT/
5ubm/+np6f/p6en/8/Pz/39/f/8gICD/FxcX/6CgoP/19fX/SUlJ/xoaGv8eHh7/Ghoa/xoaGv8YGBj/FRUV/xQUFP8VFRX/FBQU/xQUFP8QEBD/BgYG/y8v
L//j4+P/8fHx/+zs7P/u7u7/7u7u/+zs7P/r6+v/5ubm/+Li4v/o6Oj/+fn5/6Ghof8hISH/JSUl/y4uLv8oKCj/ICAg/yAgIP8iIiL/JiYm/x8fH/8WFhb/
GBgY/7Kysv/h4eH/2tra/9vb2//a2tr/2dnZ/9jY2P/X19f/2NjY/9ra2v/a2tr/2tra/9nZ2f/X19f/19fX/9fX1//X19f/19fX/9bW1v/V1dX/4ODg/+Dg
4P/f39//4ODg/9/f3//f39//39/f/9/f3//f39//39/f/9/f3//e3t7/39/f/9/f3//g4OD/4eHh/+Li4v/i4uL/4uLi/+Pj4//l5eX/6Ojo/+vr6//t7e3/
6+vr/+vr6//r6+v/7Ozs/+vr6//r6+v/6+vr/+rq6v/z8/P/zs7O/0hISP8pKSn/GBgY/ygoKP/a2tr/V1dX/xISEv8cHBz/Gxsb/x0dHf8bGxv/GBgY/xYW
Fv8VFRX/FhYW/w8PD/9qamr/sbGx/8PDw//u7u7/6Ojo/+np6f/q6ur/6urq/+rq6v/p6en/6enp/+np6f/o6Oj/6urq/1BQUP8lJSX/ICAg/0ZGRv8eHh7/
ERER/yAgIP8nJyf/ISEh/xkZGf8XFxf/Kysr/9fX1//n5+f/4eHh/+Hh4f/g4OD/39/f/9/f3//h4eH/4+Pj/+Pj4//i4uL/4ODg/9/f3//c3Nz/29vb/9ra
2v/Y2Nj/2NjY/9jY2P/W1tb/4ODg/+Dg4P/g4OD/4eHh/+Li4v/h4eH/4ODg/+Hh4f/h4eH/4eHh/+Hh4f/g4OD/4eHh/+Hh4f/g4OD/4eHh/+Li4v/i4uL/
4uLi/+Pj4//k5OT/5OTk/+Tk5P/m5ub/6Ojo/+vr6//t7e3/7u7u/+7u7v/u7u7/7u7u/+np6f/4+Pj/iYmJ/yQkJP8sLCz/ICAg/xAQEP9gYGD/SUlJ/xAQ
EP8XFxf/Ghoa/yAgIP8fHx//Gxsb/xgYGP8YGBj/Ghoa/xUVFf+JiYn//////+zs7P/m5ub/6Ojo/+jo6P/n5+f/5+fn/+fn5//n5+f/5ubm/+Xl5f/09PT/
rKys/xsbG/8oKCj/HBwc/yQkJP9iYmL/V1dX/xwcHP8bGxv/IyMj/xkZGf8PDw//RkZG/+bm5v/h4eH/4uLi/+Li4v/j4+P/5OTk/+Tk5P/l5eX/6Ojo/+jo
6P/m5ub/5eXl/+Tk5P/i4uL/4ODg/97e3v/b29v/2tra/9jY2P/Y2Nj/3t7e/9/f3//f39//4ODg/+Hh4f/h4eH/4uLi/+Li4v/i4uL/4uLi/+Li4v/h4eH/
4uLi/+Li4v/h4eH/4eHh/+Li4v/i4uL/4uLi/+Li4v/j4+P/4+Pj/+Tk5P/k5OT/4+Pj/+Pj4//l5eX/5+fn/+jo6P/p6en/6enp/+Xl5f/19fX/mpqa/yEh
If8oKCj/ICAg/xkZGf8UFBT/Hh4e/xcXF/8YGBj/Gxsb/yMjI/8iIiL/Hx8f/xwcHP8bGxv/ICAg/yIiIv9mZmb/5+fn/+Hh4f/k5OT/5OTk/+Xl5f/l5eX/
5eXl/+Xl5f/l5eX/5+fn/+jo6P/z8/P/W1tb/x0dHf8mJib/Gxsb/yUlJf/CwsL//////6+vr/8hISH/ERER/xYWFv8ODg7/Y2Nj//Dw8P/g4OD/4+Pj/+Tk
5P/k5OT/5OTk/+Xl5f/l5eX/5ubm/+fn5//n5+f/5+fn/+jo6P/n5+f/5ubm/+Xl5f/j4+P/4eHh/+Hh4f/g4OD/3d3d/93d3f/d3d3/3d3d/9/f3//f39//
4ODg/+Dg4P/h4eH/4uLi/+Li4v/i4uL/4eHh/+Hh4f/i4uL/4eHh/+Hh4f/i4uL/4+Pj/+Tk5P/j4+P/5eXl/+bm5v/l5eX/5+fn/+jo6P/p6en/6+vr/+vr
6//s7Oz/7Ozs/+rq6v/5+fn/lZWV/yYmJv8rKyv/ICAg/xsbG/8cHBz/ERER/xISEv8GBgb/CgoK/yAgIP8mJib/JiYm/yQkJP8jIyP/KCgo/zAwMP9LS0v/
1NTU/+3t7f/o6Oj/6urq/+vr6//s7Oz/7e3t/+zs7P/s7Oz/6urq//X19f/FxcX/IiIi/yQkJP8dHR3/FRUV/zAwMP9qamr/6+vr//z8/P/Hx8f/UFBQ/zY2
Nv8LCwv/i4uL//r6+v/o6Oj/6+vr/+vr6//q6ur/6enp/+jo6P/m5ub/5eXl/+Tk5P/k5OT/5OTk/+bm5v/m5ub/5ubm/+bm5v/l5eX/5eXl/+Xl5f/m5ub/
3d3d/93d3f/d3d3/3t7e/97e3v/e3t7/3t7e/9/f3//f39//4ODg/+Dg4P/f39//39/f/9/f3//g4OD/4ODg/+Hh4f/h4eH/4uLi/+Pj4//k5OT/5ubm/+fn
5//l5eX/5ubm/+bm5v/p6en/6+vr/+zs7P/u7u7/7+/v//Dw8P/4+Pj/gICA/ykpKf8qKir/IiIi/yAgIP8SEhL/lZWV/66urv9bW1v/aGho/y8vL/8xMTH/
NTU1/zExMf8uLi7/Ly8v/zg4OP8/Pz//qamp//v7+//w8PD/8/Pz//Pz8//09PT/9fX1//T09P/09PT/8PDw//////94eHj/Ghoa/ycnJ/8dHR3/FhYW/zIy
Mv9/f3//8vLy/+vr6//19fX//////3h4eP8EBAT/t7e3//X19f/o6Oj/6+vr/+rq6v/r6+v/6+vr/+vr6//q6ur/6urq/+np6f/n5+f/5+fn/+fn5//m5ub/
6Ojo/+fn5//l5eX/5+fn/+bm5v/j4+P/2tra/9nZ2f/Z2dn/3Nzc/93d3f/d3d3/39/f/+Dg4P/g4OD/4ODg/9/f3//e3t7/39/f/9/f3//f39//4ODg/+Hh
4f/h4eH/4eHh/+Li4v/i4uL/4uLi/+Li4v/j4+P/5eXl/+bm5v/l5eX/5+fn/+np6f/q6ur/6+vr/+np6f/7+/v/ioqK/yYmJv8qKir/JiYm/xMTE/91dXX/
///////////t7e3/w8PD/z4+Pv8oKCj/JCQk/yoqKv8zMzP/Ojo6/0ZGRv9GRkb/dHR0/+/v7//x8fH/7e3t//Ly8v/y8vL/9PT0//Hx8f/u7u7//f39/97e
3v8tLS3/JSUl/yIiIv8aGhr/GRkZ/zs7O//FxcX//////+/v7//u7u7//f39/2BgYP8SEhL/1dXV//X19f/q6ur/5+fn/+rq6v/q6ur/6urq/+rq6v/r6+v/
7e3t/+vr6//r6+v/5ubm/+bm5v/q6ur/6urq/+np6f/p6en/5OTk/9ra2v/V1dX/2dnZ/9nZ2f/Y2Nj/2tra/9nZ2f/W1tb/2tra/97e3v/b29v/3t7e/+Hh
4f/j4+P/4uLi/+Dg4P/h4eH/4uLi/+Li4v/h4eH/4uLi/+Dg4P/i4uL/4uLi/+Pj4//k5OT/4+Pj/+Xl5f/l5eX/5+fn/+jo6P/p6en/6Ojo//Hx8f/Ly8v/
UVFR/zExMf8kJCT/KSkp/yIiIv9GRkb/YGBg/1lZWf9CQkL/JiYm/x0dHf8YGBj/FhYW/xcXF/8aGhr/JSUl/zExMf80NDT/Q0ND/5+fn///////+/v7/+7u
7v/x8fH/8PDw//r6+v//////6+vr/1JSUv8YGBj/IiIi/xsbG/8bGxv/Hh4e/0BAQP+Dg4P/29vb//b29v/u7u7/+vr6/1NTU/8kJCT/6Ojo//f39//w8PD/
6urq//j4+P/19fX/8vLy//Ly8v/v7+//6+vr/+zs7P/s7Oz/6Ojo/+rq6v/m5ub/7e3t/+zs7P/u7u7/6Ojo/+np6f/l5eX/oaGh/5mZmf+ioqL/paWl/7q6
uv/ExMT/ycnJ/83Nzf/Q0ND/yMjI/8zMzP/IyMj/0dHR/9vb2//a2tr/29vb/93d3f/h4eH/5OTk/+Tk5P/i4uL/4+Pj/+Tk5P/k5OT/5eXl/+fn5//n5+f/
5+fn/+fn5//p6en/7Ozs/+/v7/9SUlL/LS0t/1lZWf8ZGRn/Gxsb/xoaGv8SEhL/JSUl/y8vL/8qKir/Ghoa/xkZGf8bGxv/HBwc/xkZGf8XFxf/FRUV/xAQ
EP8RERH/FxcX/x8fH/9eXl7/vb29///////x8fH/9vb2/8LCwv+EhIT/QkJC/xQUFP8XFxf/Ghoa/xsbG/8eHh7/Kioq/zAwMP8+Pj7/fHx8//b29v/y8vL/
/Pz8/zs7O/9fX1///////+3t7f/Y2Nj/vb29/8jIyP/X19f/5OTk/+Hh4f/X19f/5ubm/+3t7f/29vb/8/Pz/9DQ0P+enp7/qqqq/87Ozv/Ly8v/yMjI/8DA
wP+mpqb/jo6O/3Z2dv9mZmb/Y2Nj/2xsbP+AgID/e3t7/4SEhP+AgID/ioqK/5aWlv+pqan/uLi4/8nJyf/Hx8f/ycnJ/8jIyP/Hx8f/ycnJ/7y8vP+srKz/
ycnJ/9nZ2f/W1tb/19fX/9vb2//d3d3/5OTk/+rq6v/g4OD/5eXl/6Wlpf83Nzf/ZmZm/z4+Pv8UFBT/GRkZ/xoaGv8kJCT/KCgo/ykpKf8aGhr/Gxsb/xwc
HP8bGxv/JSUl/y8vL/8nJyf/Ghoa/xYWFv8TExP/FxcX/xkZGf8RERH/HBwc/46Ojv/u7u7//////0hISP8AAAD/EBAQ/x0dHf8aGhr/FBQU/xcXF/8cHBz/
Ly8v/zIyMv9CQkL/QUFB/8rKyv/4+Pj/y8vL/yYmJv9tbW3/sLCw/5eXl/+Li4v/hoaG/4eHh/+IiIj/i4uL/4WFhf+CgoL/iYmJ/5KSkv+lpaX/lZWV/3Nz
c/9tbW3/ampq/25ubv91dXX/ampq/2JiYv9hYWH/u7u7/5qamv+EhIT/i4uL/4+Pj/9zc3P/b29v/3R0dP+NjY3/nJyc/4SEhP+Xl5f/np6e/3Z2dv+VlZX/
p6en/8DAwP/Dw8P/q6ur/6ampv+oqKj/s7Oz/8LCwv/ExMT/xMTE/7+/v//CwsL/vr6+/7i4uP+wsLD/p6en/1paWv9mZmb/RUVF/yMjI/8XFxf/FBQU/x0d
Hf8iIiL/HBwc/xQUFP8cHBz/IiIi/yEhIf8cHBz/Gxsb/zY2Nv8+Pj7/KCgo/xwcHP8YGBj/FxcX/xoaGv8jIyP/HBwc/w8PD/9DQ0P/mpqa/0JCQv8gICD/
Ghoa/yQkJP9DQ0P/ISEh/xYWFv8cHBz/KCgo/zU1Nf9ERET/RUVF/46Ojv+pqan/gICA/x8fH/98fHz/kZGR/4aGhv95eXn/dHR0/319ff9ycnL/dHR0/3V1
df91dXX/cnJy/21tbf9vb2//aGho/2lpaf9lZWX/ZmZm/3Nzc/9xcXH/a2tr/2hoaP9qamr/dXV1/19fX/+Dg4P/lJSU/3p6ev9/f3//hYWF/3Z2dv+AgID/
jY2N/4CAgP+EhIT/mJiY/4WFhf9gYGD/fn5+/5qamv+wsLD/m5ub/6ioqP/CwsL/oKCg/7a2tv+srKz/srKy/8DAwP/CwsL/uLi4/7W1tf/CwsL/a2tr/1tb
W/9HR0f/ISEh/yAgIP8VFRX/ExMT/xYWFv8eHh7/FhYW/xQUFP8YGBj/Gxsb/x4eHv8fHx//GBgY/yUlJf89PT3/JSUl/x0dHf8aGhr/GBgY/xoaGv8wMDD/
Kysr/yIiIv8UFBT/FhYW/0FBQf9UVFT/Nzc3/yIiIv8hISH/LS0t/yEhIf8eHh7/Kioq/zg4OP8+Pj7/UlJS/42Njf+Tk5P/bW1t/yoqKv98fHz/cXFx/1hY
WP9KSkr/QkJC/z4+Pv9OTk7/V1dX/1xcXP9bW1v/Wlpa/1lZWf9cXFz/XV1d/2BgYP9fX1//X19f/2BgYP9gYGD/Y2Nj/2NjY/9aWlr/i4uL/1RUVP99fX3/
n5+f/6Ghof9+fn7/nJyc/3p6ev88PDz/QkJC/3x8fP+MjIz/gYGB/1lZWf9JSUn/Tk5O/zs7O/9nZ2f/fX19/42Njf+1tbX/tLS0/8LCwv+xsbH/tbW1/7q6
uv+fn5//nJyc/52dnf+Hh4f/SEhI/0dHR/8fHx//HBwc/xkZGf8UFBT/FBQU/xUVFf8dHR3/FxcX/xQUFP8VFRX/FhYW/xYWFv8fHx//KSkp/yAgIP8sLCz/
NjY2/xoaGv8dHR3/FxcX/xQUFP8dHR3/Li4u/y0tLf8tLS3/HBwc/yEhIf8vLy//Ly8v/zExMf8RERH/FBQU/yMjI/8dHR3/LS0t/zU1Nf85OTn/Tk5O/3Jy
cv9xcXH/SkpK/zExMf9TU1P/PT09/05OTv9RUVH/SEhI/0lJSf9NTU3/Tk5O/01NTf9KSkr/SEhI/0VFRf9HR0f/R0dH/0lJSf9KSkr/T09P/1dXV/9TU1P/
TExM/0RERP9CQkL/pKSk/4qKiv9mZmb/a2tr/2pqav9ZWVn/XV1d/0JCQv9MTEz/b29v/29vb/+ampr/pKSk/3d3d/9YWFj/UlJS/6Wlpf+qqqr/iYmJ/5eX
l/+FhYX/np6e/5WVlf98fHz/jIyM/5mZmf+EhIT/dHR0/3t7e/84ODj/Pj4+/yMjI/8YGBj/GBgY/xcXF/8VFRX/FBQU/xYWFv8ZGRn/FhYW/xUVFf8WFhb/
FxcX/w4ODv8VFRX/JiYm/x4eHv8aGhr/LCws/yYmJv8YGBj/Hx8f/xkZGf8TExP/ICAg/yQkJP8yMjL/KCgo/yEhIf8jIyP/KCgo/yoqKv8SEhL/W1tb/25u
bv8gICD/NTU1/zc3N/82Njb/W1tb/1paWv9MTEz/NDQ0/zs7O/9BQUH/ODg4/0pKSv9GRkb/PDw8/z4+Pv9ISEj/TU1N/01NTf9RUVH/SkpK/0ZGRv9JSUn/
SkpK/0pKSv9PT0//U1NT/0pKSv8+Pj7/QUFB/0VFRf9LS0v/k5OT/319ff9jY2P/a2tr/2ZmZv9TU1P/VlZW/1VVVf9kZGT/SkpK/1hYWP+Kior/ioqK/15e
Xv9UVFT/ZGRk/4yMjP9zc3P/hoaG/7e3t/+NjY3/cXFx/3x8fP9DQ0P/JiYm/zQ0NP9OTk7/WVlZ/0VFRf8wMDD/NDQ0/xgYGP8YGBj/FxcX/xUVFf8UFBT/
FRUV/xQUFP8VFRX/GRkZ/xgYGP8KCgr/Tk5O/05OTv9dXV3/jY2N/4aGhv8vLy//JSUl/zc3N/8WFhb/DAwM/xYWFv8XFxf/FBQU/xsbG/8sLCz/LS0t/yMj
I/8cHBz/KSkp/x0dHf8mJib/YmJi/1lZWf8lJSX/MzMz/zo6Ov9RUVH/RkZG/0ZGRv9ZWVn/Ojo6/0BAQP9GRkb/QUFB/zs7O/83Nzf/NDQ0/zg4OP9FRUX/
SkpK/0ZGRv9NTU3/UFBQ/0pKSv9MTEz/UlJS/1RUVP9JSUn/Pz8//zc3N/8+Pj7/RUVF/0tLS/9QUFD/OTk5/3BwcP+BgYH/XV1d/4eHh/92dnb/gYGB/2dn
Z/9XV1f/QkJC/z4+Pv9MTEz/Q0ND/0BAQP9sbGz/W1tb/zU1Nf9ubm7/dHR0/1JSUv9ubm7/SUlJ/2BgYP+EhIT/QEBA/zg4OP9sbGz/Tk5O/y4uLv9GRkb/
Jycn/xgYGP8XFxf/FhYW/xQUFP8UFBT/FRUV/xQUFP8UFBT/FhYW/xsbG/8NDQ3/YWFh/7S0tP+urq7/jY2N/0BAQP+QkJD/enp6/4qKiv91dXX/U1NT/0BA
QP8ZGRn/Hh4e/xUVFf8gICD/MDAw/yUlJf8jIyP/IyMj/xcXF/8mJib/bW1t/4mJif8mJib/Kioq/y0tLf84ODj/VFRU/3Nzc/9ycnL/SUlJ/1lZWf9NTU3/
RkZG/0lJSf9CQkL/NjY2/zo6Ov9JSUn/SUlJ/0RERP9FRUX/TExM/1NTU/9PT0//SUlJ/0BAQP9AQED/OTk5/zY2Nv9AQED/RERE/0xMTP9MTEz/YWFh/2xs
bP+ampr/mJiY/4iIiP+IiIj/fHx8/0FBQf9ERET/NDQ0/zIyMv9YWFj/cHBw/0pKSv9HR0f/RkZG/1NTU/9hYWH/Z2dn/2xsbP+2trb/xcXF/29vb/9ra2v/
bW1t/3h4eP9YWFj/Ojo6/2FhYf9FRUX/HBwc/xoaGv8ZGRn/FxcX/xQUFP8UFBT/FhYW/xQUFP8UFBT/FBQU/xgYGP8PDw//eXl5/zo6Ov+RkZH/hoaG/yUl
Jf+ampr/pKSk/1RUVP+Pj4//k5OT/3Jycv8iIiL/aWlp/2NjY/8yMjL/Hh4e/ygoKP8hISH/HR0d/xUVFf8rKyv/RkZG/0JCQv8jIyP/MDAw/y8vL/8sLCz/
aWlp/1JSUv9paWn/Q0ND/3Fxcf9sbGz/VVVV/1JSUv9ISEj/SEhI/0VFRf9ISEj/SUlJ/0pKSv9CQkL/TU1N/05OTv9GRkb/RUVF/z09Pf9AQED/SUlJ/zc3
N/87Ozv/RERE/0xMTP9FRUX/e3t7/1BQUP9gYGD/ODg4/0FBQf9DQ0P/VVVV/1VVVf9nZ2f/UVFR/y8vL/+Li4v/o6Oj/1RUVP9YWFj/SUlJ/1ZWVv9cXFz/
XFxc/2ZmZv9eXl7/RERE/3V1df9dXV3/Ojo6/2dnZ/9DQ0P/WFhY/z4+Pv8fHx//HBwc/xoaGv8ZGRn/FhYW/xQUFP8UFBT/GBgY/xUVFf8UFBT/FxcX/xYW
Fv8ODg7/aWlp/zIyMv+AgID/hYWF/1RUVP9oaGj/kJCQ/01NTf+Kior/vb29/2BgYP8FBQX/mZmZ/6Ghof8VFRX/GBgY/yYmJv8dHR3/FhYW/xcXF/8nJyf/
Ojo6/z8/P/8iIiL/KCgo/zQ0NP84ODj/U1NT/zo6Ov9BQUH/MDAw/01NTf9QUFD/RkZG/0lJSf9AQED/TExM/05OTv9ISEj/SkpK/01NTf9LS0v/SUlJ/0xM
TP9MTEz/S0tL/0FBQf9ISEj/T09P/zg4OP84ODj/QUFB/0NDQ/9DQ0P/dnZ2/0VFRf81NTX/MDAw/0JCQv9lZWX/fX19/4SEhP9ERET/XFxc/zo6Ov9fX1//
bW1t/0xMTP9CQkL/Q0ND/0xMTP+dnZ3/oKCg/4mJif+QkJD/Pz8//0BAQP82Njb/RkZG/01NTf9QUFD/MDAw/xsbG/8dHR3/GRkZ/xgYGP8WFhb/FBQU/xQU
FP8UFBT/FRUV/xMTE/8WFhb/Gxsb/xkZGf8WFhb/FhYW/xkZGf8ZGRn/Ojo6/0VFRf88PDz/YWFh/2lpaf+SkpL/dnZ2/3d3d/8bGxv/d3d3/319ff8jIyP/
Dw8P/xwcHP8bGxv/FBQU/xkZGf8gICD/NDQ0/1VVVf8oKCj/ICAg/zU1Nf9AQED/T09P/2RkZP9NTU3/Jycn/z8/P/9NTU3/Tk5O/0lJSf9PT0//RkZG/0ZG
Rv9RUVH/UFBQ/0pKSv9OTk7/T09P/1NTU/87Ozv/RUVF/z8/P/9BQUH/TU1N/zw8PP83Nzf/PDw8/zk5Of9CQkL/TExM/15eXv8yMjL/MTEx/1lZWf+JiYn/
fX19/2BgYP8/Pz//eHh4/35+fv9ycnL/dnZ2/4mJif9QUFD/NTU1/z8/P/9QUFD/hoaG/2hoaP93d3f/hISE/ywsLP82Njb/Tk5O/0xMTP8yMjL/GRkZ/xoa
Gv8XFxf/GBgY/xQUFP8MDAz/KCgo/xsbG/8SEhL/FBQU/xQUFP8YGBj/Gxsb/xsbG/8ZGRn/GRkZ/xcXF/8WFhb/FxcX/w0NDf8SEhL/Dw8P/xwcHP8jIyP/
Kysr/zc3N/8lJSX/SUlJ/1ZWVv8gICD/ERER/xYWFv8ZGRn/FRUV/xgYGP8aGhr/LS0t/11dXf8mJib/Hh4e/zU1Nf83Nzf/T09P/2JiYv9HR0f/Ly8v/0RE
RP89PT3/Y2Nj/0dHR/9ISEj/SEhI/1ZWVv9nZ2f/bm5u/1dXV/9BQUH/Ozs7/0JCQv9GRkb/VlZW/z4+Pv9LS0v/QUFB/0BAQP82Njb/Nzc3/zk5Of85OTn/
eHh4/19fX/8tLS3/ISEh/zY2Nv+pqan/oKCg/7e3t/+kpKT/m5ub/29vb/9bW1v/g4OD/9fX1/+Kior/Kysr/y8vL/8rKyv/mZmZ/1VVVf8WFhb/JiYm/zY2
Nv9DQ0P/MzMz/yYmJv8WFhb/FhYW/xUVFf8XFxf/FBQU/xgYGP9GRkb/UFBQ/xkZGf8TExP/FBQU/xUVFf8UFBT/DAwM/wsLC/8MDAz/DAwM/wsLC/8ODg7/
FhYW/xcXF/8VFRX/Ghoa/xISEv8TExP/ERER/w8PD/8TExP/ERER/xcXF/8TExP/FhYW/xUVFf8VFRX/FBQU/xcXF/8bGxv/IiIi/3p6ev80NDT/Ghoa/ygo
KP9TU1P/qKio/46Ojv83Nzf/ZGRk/3Nzc/9dXV3/XFxc/1NTU/9UVFT/Xl5e/2dnZ/9mZmb/a2tr/1JSUv9AQED/Ojo6/zIyMv8+Pj7/Pj4+/zg4OP8+Pj7/
QEBA/z09Pf8/Pz//QkJC/0JCQv8/Pz//VFRU/zo6Ov87Ozv/Li4u/zw8PP9vb2//lJSU/56env+UlJT/c3Nz/2dnZ/9xcXH/eHh4/2hoaP9cXFz/Ozs7/0hI
SP8lJSX/ampq/5SUlP9kZGT/NDQ0/4GBgf84ODj/ExMT/xYWFv8VFRX/FRUV/xcXF/8PDw//ExMT/1FRUf9WVlb/MzMz/xUVFf8UFBT/FRUV/xQUFP8fHx//
ZWVl/2FhYf9UVFT/Tk5O/z8/P/82Njb/ODg4/ykpKf8QEBD/FRUV/xMTE/8MDAz/EBAQ/xMTE/8UFBT/FhYW/xYWFv8XFxf/FhYW/xYWFv8UFBT/FRUV/xkZ
Gf8aGhr/LCws/2pqav8kJCT/IiIi/yYmJv9lZWX/wsLC/6ampv85OTn/c3Nz/2VlZf9oaGj/e3t7/46Ojv9ra2v/fHx8/2ZmZv9/f3//UFBQ/0ZGRv9OTk7/
TExM/zk5Of8mJib/PT09/2RkZP9GRkb/SUlJ/0VFRf9NTU3/T09P/0xMTP9NTU3/KSkp/y4uLv8uLi7/KSkp/0FBQf8/Pz//PT09/01NTf9mZmb/i4uL/4WF
hf99fX3/o6Oj/3Z2dv9aWlr/UFBQ/01NTf8yMjL/Ojo6/2RkZP+AgID/qKio/3R0dP8QEBD/FhYW/xUVFf8VFRX/GBgY/w0NDf8rKyv/nJyc/5OTk/+Kior/
MjIy/w0NDf8WFhb/GBgY/wsLC/9RUVH/2NjY/8DAwP++vr7/xcXF/7Kysv++vr7/2dnZ/8bGxv+Ojo7/Kysr/yEhIf9BQUH/LCws/x4eHv8TExP/DQ0N/wsL
C/8JCQn/DQ0N/xEREf8TExP/FRUV/xoaGv8eHh7/MDAw/0xMTP8eHh7/JCQk/ygoKP9TU1P/rKys/3BwcP9CQkL/dHR0/zIyMv84ODj/YWFh/4mJif9ubm7/
XV1d/2JiYv+FhYX/TU1N/zg4OP9BQUH/SkpK/0RERP9KSkr/SUlJ/0lJSf9DQ0P/RUVF/0FBQf8+Pj7/MjIy/zw8PP9DQ0P/XFxc/zc3N/8+Pj7/b29v/2Ji
Yv9DQ0P/b29v/319ff9/f3//pqam/3t7e/9paWn/dnZ2/6Wlpf+cnJz/c3Nz/5WVlf+dnZ3/iYmJ/1VVVf+IiIj/vLy8/zk5Of8VFRX/FhYW/xUVFf8YGBj/
DQ0N/ysrK/+8vLz/gICA/3BwcP9dXV3/QEBA/w4ODv8WFhb/GBgY/woKCv9iYmL/09PT/7CwsP+zs7P/yMjI/7S0tP/BwcH/4eHh/93d3f/Hx8f/NDQ0/3Jy
cv/Dw8P/paWl/6SkpP+Tk5P/g4OD/3d3d/9sbGz/RUVF/zY2Nv8hISH/ExMT/xsbG/8gICD/ODg4/0pKSv8dHR3/Jycn/y8vL/9FRUX/VVVV/yYmJv9cXFz/
Q0ND/zk5Of85OTn/Ozs7/1BQUP9MTEz/Nzc3/zExMf9VVVX/X19f/yMjI/80NDT/QUFB/0BAQP9zc3P/fX19/1dXV/9KSkr/TExM/0ZGRv8/Pz//RkZG/z09
Pf8zMzP/wMDA/66urv90dHT/dHR0/4eHh/+Dg4P/cnJy/4GBgf+Tk5P/jo6O/2tra/9XV1f/QEBA/zIyMv9UVFT/ZWVl/5eXl/+hoaH/mpqa/21tbf8zMzP/
enp6/yMjI/8JCQn/GRkZ/xgYGP8MDAz/ICAg/5OTk/+RkZH/Gxsb/yIiIv81NTX/JiYm/xEREf8VFRX/GBgY/w4ODv9AQED/zMzM/8XFxf+Li4v/aWlp/29v
b/+Dg4P/q6ur/8zMzP+np6f/HBwc/5aWlv+9vb3/pqam/7q6uv+4uLj/vLy8/7i4uP/AwMD/ZWVl/z8/P/8lJSX/EhIS/xkZGf8fHx//MDAw/0ZGRv8hISH/
KSkp/y8vL/87Ozv/SkpK/yAgIP80NDT/Li4u/z09Pf8+Pj7/NTU1/zExMf9ERET/OTk5/ygoKP9TU1P/X19f/1tbW/89PT3/NjY2/zMzM/9zc3P/m5ub/1pa
Wv85OTn/OTk5/0VFRf9PT0//Xl5e/0xMTP9ISEj/tLS0/3t7e/9CQkL/Kysr/05OTv9WVlb/bGxs/09PT/84ODj/SEhI/y4uLv8oKCj/Ozs7/0JCQv9oaGj/
fn5+/5ycnP+pqan/sbGx/5qamv9DQ0P/TU1N/19fX/82Njb/CQkJ/wkJCf80NDT/lZWV/5aWlv+cnJz/Xl5e/3h4eP+pqan/SkpK/woKCv8WFhb/FBQU/xYW
Fv8JCQn/RkZG/9PT0/9iYmL/AAAA/xAQEP8EBAT/NTU1/7q6uv8nJyf/BwcH/4mJif/MzMz/mpqa/5KSkv+enp7/rKys/6Ojo/+np6f/Pj4+/yIiIv8oKCj/
EhIS/xcXF/8cHBz/IiIi/zg4OP8uLi7/Kysr/zMzM/89PT3/KSkp/zAwMP9DQ0P/Nzc3/zw8PP82Njb/Ly8v/zU1Nf87Ozv/T09P/zk5Of9BQUH/QkJC/2xs
bP9eXl7/Nzc3/0VFRf9ERET/SUlJ/3l5ef9qamr/T09P/zc3N/8+Pj7/QUFB/0NDQ/87Ozv/iIiI/2NjY/8uLi7/JiYm/x8fH/8lJSX/Kioq/zU1Nf9UVFT/
W1tb/11dXf+JiYn/mZmZ/6+vr//ExMT/u7u7/6Ojo/+ZmZn/qamp/6mpqf97e3v/eHh4/7CwsP/Jycn/n5+f/3Jycv+lpaX/l5eX/3x8fP+ioqL/jIyM/5+f
n/+8vLz/NTU1/w0NDf8WFhb/FBQU/xQUFP8XFxf/BAQE/1ZWVv9eXl7/DQ0N/x0dHf8MDAz/Q0ND//Dw8P90dHT/BQUF/ycnJ/+wsLD/k5OT/wsLC/8aGhr/
FxcX/2hoaP9zc3P/EhIS/yAgIP8fHx//ExMT/xUVFf8XFxf/Hh4e/y8vL/83Nzf/MjIy/zY2Nv8zMzP/ICAg/09PT/89PT3/MjIy/y4uLv8xMTH/Kysr/ycn
J/9NTU3/T09P/zMzM/8cHBz/FhYW/yMjI/8wMDD/Kioq/1JSUv9JSUn/MjIy/1JSUv9mZmb/XV1d/0ZGRv8yMjL/MTEx/zAwMP85OTn/QEBA/zExMf8qKir/
PT09/zw8PP9WVlb/bm5u/4mJif+xsbH/tbW1/7Gxsf+3t7f/zMzM/6CgoP+VlZX/wsLC/6Wlpf+QkJD/jY2N/46Ojv+QkJD/j4+P/5mZmf+zs7P/wcHB/7Gx
sf+VlZX/iIiI/6Ojo/+wsLD/iYmJ/5qamv+8vLz/Jycn/xAQEP8VFRX/FBQU/xQUFP8UFBT/FxcX/xAQEP8XFxf/FhYW/xUVFf8QEBD/np6e//T09P+Kior/
BwcH/xQUFP9CQkL/cXFx/wwMDP8XFxf/BAQE/4+Pj/+ZmZn/CgoK/xcXF/8XFxf/FBQU/xUVFf8VFRX/Ghoa/ygoKP85OTn/MjIy/zQ0NP8kJCT/KSkp/1BQ
UP8vLy//Kioq/yAgIP8lJSX/KSkp/ywsLP9wcHD/pqam/4eHh/9VVVX/X19f/2BgYP8uLi7/LCws/yEhIf8nJyf/JSUl/0ZGRv96enr/fn5+/2VlZf9LS0v/
NDQ0/0VFRf9WVlb/W1tb/2FhYf+MjIz/urq6/7Kysv+1tbX/r6+v/6ampv+QkJD/p6en/6ioqP+hoaH/z8/P/4SEhP+Ghob/rq6u/7Gxsf+kpKT/np6e/6Oj
o/+ampr/gICA/52dnf+pqan/n5+f/6ysrP+4uLj/kJCQ/3V1df+wsLD/kJCQ/6CgoP+Dg4P/FhYW/xMTE/8UFBT/FBQU/xQUFP8UFBT/FhYW/xcXF/8WFhb/
FxcX/woKCv9xcXH/0tLS/+Hh4f9KSkr/CgoK/xkZGf8YGBj/GBgY/xcXF/8MDAz/Nzc3/8jIyP+BgYH/QEBA/yUlJf8eHh7/Gxsb/xUVFf8VFRX/FRUV/xsb
G/8nJyf/Kysr/ygoKP8qKir/RUVF/01NTf87Ozv/NjY2/zw8PP82Njb/NTU1/zExMf9KSkr/n5+f/4WFhf9sbGz/gYGB/76+vv9wcHD/NjY2/0RERP8yMjL/
NDQ0/0JCQv9CQkL/VVVV/5CQkP+RkZH/hISE/52dnf+Li4v/rKys/6enp/+ioqL/ioqK/52dnf+fn5//hoaG/6SkpP+cnJz/kpKS/7Gxsf+rq6v/np6e/yws
LP87Ozv/Z2dn/6Ojo/+hoaH/q6ur/6Wlpf+Wlpb/gYGB/5OTk/+2trb/mZmZ/8fHx/+5ubn/XFxc/yMjI/9iYmL/d3d3/2BgYP8rKyv/FBQU/xQUFP8UFBT/
FBQU/xQUFP8UFBT/FRUV/xYWFv8ZGRn/CQkJ/1dXV/+vr6//xsbG/7+/v/8UFBT/FBQU/xQUFP8XFxf/FBQU/w8PD/8lJSX/rKys/7Kysv8+Pj7/RERE/zs7
O/8oKCj/Gxsb/xYWFv8UFBT/FRUV/xgYGP8bGxv/IiIi/yYmJv8yMjL/SEhI/0ZGRv9FRUX/RUVF/zw8PP85OTn/NjY2/ycnJ/8jIyP/NDQ0/1FRUf98fHz/
Wlpa/2lpaf9iYmL/JiYm/z8/P/9AQED/HR0d/1paWv+UlJT/j4+P/4CAgP9UVFT/YWFh/7Ozs/+8vLz/1NTU/7q6uv90dHT/UlJS/zU1Nf85OTn/i4uL/7i4
uP+NjY3/l5eX/6Ojo/+Kior/lJSU/y0tLf8mJib/JSUl/8DAwP/Ozs7/qqqq/319ff9paWn/cHBw/6Kiov/BwcH/l5eX/8/Pz/+Tk5P/Hx8f/zAwMP9FRUX/
X19f/3Fxcf80NDT/ExMT/xUVFf8UFBT/FBQU/xQUFP8UFBT/FBQU/xkZGf8ICAj/TExM/6+vr/+bm5v/zMzM/2JiYv8JCQn/FhYW/xQUFP8WFhb/Ghoa/wsL
C/+CgoL/5OTk/1NTU/8zMzP/Ozs7/zAwMP9xcXH/bm5u/ysrK/8SEhL/FhYW/xYWFv8YGBj/HBwc/ygoKP8+Pj7/RkZG/z4+Pv9AQED/Ozs7/zQ0NP81NTX/
MzMz/y0tLf8kJCT/Kioq/zk5Of9hYWH/h4eH/2lpaf8xMTH/IiIi/zY2Nv9bW1v/Ojo6/0BAQP85OTn/Q0ND/zQ0NP8YGBj/HR0d/0dHR/9dXV3/jIyM/5ub
m/9TU1P/Ozs7/zk5Of89PT3/kJCQ/3Fxcf9WVlb/d3d3/3Z2dv9WVlb/R0dH/0NDQ/82Njb/Q0ND/62trf+tra3/T09P/yQkJP8zMzP/RUVF/5eXl/+bm5v/
iIiI/9bW1v9/f3//FxcX/0RERP9QUFD/RUVF/1hYWP8zMzP/EhIS/xUVFf8UFBT/FBQU/xQUFP8UFBT/FxcX/wsLC/82Njb/wMDA/6urq/+jo6P/dHR0/xMT
E/8aGhr/FBQU/xQUFP8ZGRn/CwsL/3V1df/Hx8f/ra2t/xQUFP8/Pz//LS0t/zAwMP82Njb/SEhI/0JCQv8TExP/FhYW/xUVFf8WFhb/FxcX/ykpKf9BQUH/
Pz8//0JCQv9JSUn/Q0ND/zU1Nf87Ozv/QEBA/yUlJf8wMDD/Pj4+/zMzM/9FRUX/Xl5e/zw8PP85OTn/Kysr/yYmJv8bGxv/RkZG/2lpaf8hISH/Jycn/yAg
IP8fHx//KCgo/ycnJ/8hISH/QUFB/0FBQf9GRkb/RkZG/0NDQ/9LS0v/ZmZm/z09Pf88PDz/PT09/0ZGRv9OTk7/S0tL/0NDQ/84ODj/JiYm/z09Pf9cXFz/
RUVF/ysrK/8iIiL/ISEh/4qKiv9iYmL/TU1N/4eHh/+Ojo7/cnJy/05OTv9LS0v/NTU1/zQ0NP8sLCz/ERER/xQUFP8UFBT/FBQU/xQUFP8WFhb/Dw8P/yIi
Iv+tra3/xcXF/7y8vP97e3v/DQ0N/xcXF/8cHBz/FRUV/xcXF/8ICAj/SEhI/9zc3P/Pz8//RUVF/w8PD/8xMTH/RUVF/0xMTP88PDz/Ly8v/zs7O/8hISH/
FBQU/xcXF/8WFhb/FhYW/y0tLf9AQED/Pz8//0FBQf8/Pz//Q0ND/zg4OP8xMTH/ODg4/09PT/+RkZH/c3Nz/2hoaP9jY2P/VFRU/zU1Nf83Nzf/RkZG/4GB
gf+Kior/m5ub/3h4eP9VVVX/QUFB/zU1Nf8jIyP/Kioq/yoqKv8pKSn/PDw8/zU1Nf9WVlb/WFhY/0xMTP9OTk7/RkZG/zw8PP80NDT/Nzc3/zw8PP80NDT/
Ojo6/zY2Nv88PDz/Nzc3/2xsbP+EhIT/V1dX/yEhIf8gICD/Jycn/zQ0NP9NTU3/Y2Nj/1NTU/9MTEz/SEhI/0BAQP82Njb/Ojo6/z4+Pv8rKyv/ERER/xUV
Ff8UFBT/FBQU/xUVFf8SEhL/FRUV/5qamv+9vb3/w8PD/56env8ZGRn/EhIS/xgYGP8eHh7/FxcX/wgICP9ISEj/sLCw/9/f3/+ZmZn/CAgI/xgYGP9hYWH/
oqKi/5+fn/+zs7P/tLS0/5mZmf9ubm7/AwMD/xAQEP8UFBT/FRUV/0JCQv9HR0f/PDw8/0BAQP87Ozv/RUVF/0pKSv87Ozv/Pj4+/0lJSf9iYmL/Q0ND/zMz
M/8qKir/Pj4+/1JSUv83Nzf/g4OD/7S0tP9nZ2f/S0tL/1lZWf+YmJj/i4uL/2VlZf88PDz/Jycn/y8vL/8vLy//PDw8/zk5Of88PDz/Ojo6/0BAQP9BQUH/
RkZG/zY2Nv8pKSn/MTEx/y0tLf8jIyP/JSUl/zExMf85OTn/Y2Nj/4qKiv+FhYX/g4OD/zExMf8sLCz/Nzc3/zAwMP8/Pz//SEhI/zIyMv8tLS3/RkZG/1ZW
Vv9UVFT/VFRU/1paWv8tLS3/EhIS/xcXF/8UFBT/FRUV/xMTE/8NDQ3/hISE/7+/v/+5ubn/srKy/yQkJP8ODg7/FhYW/xQUFP8fHx//Dw8P/2BgYP+enp7/
sLCw/8vLy/86Ojr/EhIS/xkZGf9eXl7/ZmZm/2JiYv+pqan/oaGh/1paWv+xsbH/dHR0/y0tLf8nJyf/LCws/0dHR/9hYWH/PT09/zAwMP8nJyf/IiIi/zY2
Nv85OTn/TU1N/01NTf9cXFz/Nzc3/xcXF/8SEhL/VFRU/6ampv9zc3P/c3Nz/39/f/+Li4v/fHx8/2NjY/+CgoL/kJCQ/4eHh/90dHT/Nzc3/y8vL/9SUlL/
NTU1/zY2Nv9AQED/Nzc3/zg4OP8+Pj7/RUVF/zo6Ov8kJCT/Jycn/yQkJP8gICD/HR0d/y8vL/8mJib/aWlp/15eXv81NTX/QkJC/0ZGRv9ERET/Ozs7/zg4
OP9FRUX/WFhY/2dnZ/9YWFj/SkpK/1tbW/9MTEz/V1dX/2ZmZv8nJyf/EBAQ/xUVFf8VFRX/FxcX/w4ODv9qamr/wsLC/7q6uv+9vb3/PDw8/w0NDf8aGhr/
FhYW/xcXF/8UFBT/YmJi/87Ozv+pqan/tra2/1hYWP8VFRX/Gxsb/xsbG/87Ozv/RERE/4eHh/+fn5//paWl/5eXl/+urq7/v7+//6SkpP+dnZ3/oqKi/5SU
lP+bm5v/pKSk/0dHR/8pKSn/Nzc3/z8/P/88PDz/LCws/z4+Pv+Ghob/j4+P/2FhYf9ERET/QEBA/11dXf+IiIj/ioqK/5mZmf9mZmb/gICA/5iYmP9sbGz/
hYWF/5GRkf9vb2//NTU1/0JCQv9HR0f/MjIy/ysrK/8rKyv/MjIy/zU1Nf87Ozv/QkJC/zIyMv8kJCT/KCgo/y4uLv8qKir/LCws/zY2Nv8xMTH/Kioq/yoq
Kv8yMjL/NDQ0/zExMf9AQED/Pj4+/0ZGRv9QUFD/T09P/05OTv9QUFD/Q0ND/0FBQf9MTEz/ZGRk/2JiYv8lJSX/ERER/xUVFf8WFhb/Dw8P/zAwMP+srKz/
sbGx/76+vv9FRUX/AAAA/wsLC/8GBgb/CwsL/w0NDf8PDw//urq6/9PT0/+1tbX/RUVF/wkJCf8cHBz/FxcX/x4eHv+QkJD/qKio/6CgoP+jo6P/rq6u/6io
qP+/v7//lJSU/4aGhv+AgID/fHx8/3x8fP+EhIT/pKSk/05OTv8SEhL/MzMz/0JCQv9UVFT/dnZ2/2FhYf+FhYX/n5+f/5ycnP9UVFT/WVlZ/3p6ev9WVlb/
LS0t/zMzM/86Ojr/dHR0/7W1tf/MzMz/urq6/6mpqf91dXX/QkJC/z4+Pv9ERET/Jycn/zQ0NP8wMDD/ODg4/z4+Pv9ISEj/SUlJ/0JCQv9WVlb/UFBQ/1lZ
Wf9CQkL/Ozs7/zs7O/8lJSX/JSUl/ykpKf8zMzP/Ojo6/zo6Ov84ODj/NTU1/ysrK/9FRUX/UFBQ/0VFRf80NDT/KSkp/0ZGRv9hYWH/W1tb/0tLS/8eHh7/
ExMT/xYWFv8VFRX/DAwM/zw8PP+zs7P/ubm5/7u7u/+QkJD/mZmZ/4aGhv+CgoL/XV1d/zo6Ov82Njb/xMTE/9vb2/9nZ2f/Ghoa/xwcHP9bW1v/Ozs7/xER
Ef+6urr/2dnZ/6mpqf/Gxsb/ycnJ/7m5uf90dHT/Tk5O/11dXf+IiIj/f39//1VVVf+BgYH/hYWF/4mJif9eXl7/W1tb/1dXV/9XV1f/oKCg/5WVlf+RkZH/
oKCg/5SUlP9PT0//U1NT/0hISP8+Pj7/QUFB/zs7O/9ISEj/ZmZm/2NjY/9kZGT/lJSU/7e3t//Kysr/zc3N/8PDw/+kpKT/Kioq/zU1Nf83Nzf/Pj4+/z4+
Pv9HR0f/R0dH/0pKSv9MTEz/RERE/0JCQv85OTn/LCws/yoqKv80NDT/Li4u/zMzM/8pKSn/MjIy/z09Pf89PT3/LS0t/ysrK/8zMzP/QkJC/0JCQv84ODj/
SUlJ/0hISP9RUVH/PDw8/y0tLf8XFxf/FBQU/xgYGP8WFhb/DAwM/0BAQP/BwcH/wcHB/9TU1P+2trb/ioqK/5mZmf+enp7/mJiY/5OTk/+lpaX/uLi4/97e
3v/Dw8P/urq6/6ysrP/X19f/WVlZ/xEREf97e3v/rq6u/5+fn/+3t7f/xcXF/6Wlpf9PT0//ODg4/zk5Of9tbW3/Pj4+/x4eHv95eXn/ioqK/25ubv9lZWX/
mJiY/+Li4v+wsLD/NjY2/3d3d/96enr/ZGRk/zw8PP9paWn/cnJy/19fX/9jY2P/d3d3/3BwcP9eXl7/SkpK/0NDQ/8/Pz//ODg4/0VFRf+Tk5P/pqam/8DA
wP+/v7//KSkp/yEhIf86Ojr/RERE/zo6Ov9CQkL/ODg4/0FBQf8yMjL/ODg4/0FBQf86Ojr/PT09/zk5Of8+Pj7/Nzc3/yUlJf8lJSX/Hx8f/yYmJv9ERET/
XV1d/0VFRf82Njb/Pz8//0hISP8+Pj7/MDAw/ycnJ/8uLi7/Nzc3/x4eHv8VFRX/FRUV/xkZGf8XFxf/Dg4O/zExMf+ZmZn/q6ur/8HBwf+qqqr/ZmZm/5WV
lf/ExMT/t7e3/5ubm/+Tk5P/b29v//z8/P+vr6//XV1d/5GRkf/b29v/XFxc/yMjI/9UVFT/n5+f/5eXl/+Tk5P/m5ub/3BwcP9OTk7/XFxc/25ubv98fHz/
OTk5/y8vL/9AQED/c3Nz/zo6Ov9VVVX/NjY2/1paWv+VlZX/mpqa/2hoaP9zc3P/VVVV/yIiIv9tbW3/XFxc/y8vL/81NTX/QkJC/4ODg/+hoaH/p6en/5ub
m/+Xl5f/fn5+/4ODg/+MjIz/dXV1/62trf+tra3/KCgo/yoqKv8wMDD/MzMz/zIyMv85OTn/QEBA/zMzM/8xMTH/OTk5/0JCQv9dXV3/T09P/zY2Nv88PDz/
QEBA/yYmJv8cHBz/UFBQ/5ubm/+qqqr/q6ur/42Njf+AgID/iYmJ/42Njf+IiIj/bW1t/zU1Nf8xMTH/JiYm/x0dHf8XFxf/FRUV/xYWFv8WFhb/FhYW/xQU
FP8WFhb/ISEh/ycnJ/8xMTH/Ojo6/z4+Pv9CQkL/Pj4+/0dHR/9XV1f/Li4u/4SEhP91dXX/Z2dn/5KSkv9mZmb/JiYm/y0tLf9AQED/ycnJ/7q6uv+vr6//
pqam/0RERP8tLS3/RkZG/0xMTP9BQUH/RUVF/zY2Nv81NTX/Q0ND/0hISP9ISEj/OTk5/zw8PP9eXl7/mZmZ/3Nzc/9iYmL/fn5+/1RUVP+FhYX/xMTE/5KS
kv+Kior/c3Nz/19fX/9wcHD/iIiI/3V1df+ioqL/np6e/5ubm/+np6f/m5ub/6mpqf+Hh4f/Ozs7/zg4OP80NDT/MzMz/zk5Of85OTn/NDQ0/zc3N/8eHh7/
QkJC/z4+Pv9ISEj/WFhY/1xcXP9HR0f/Pj4+/2xsbP+fn5//zc3N/87Ozv+0tLT/oqKi/5SUlP+VlZX/l5eX/5GRkf9eXl7/Q0ND/y4uLv8yMjL/ISEh/yAg
IP8XFxf/FBQU/xUVFf8UFBT/FBQU/xYWFv8UFBT/BgYG/wgICP8LCwv/EBAQ/w4ODv8ICAj/BwcH/wwMDP8NDQ3/EhIS/xEREf8KCgr/EBAQ/wgICP8NDQ3/
HR0d/ysrK/8jIyP/pKSk/8TExP/S0tL/0dHR/4ODg/9mZmb/ioqK/39/f/+FhYX/SUlJ/ywsLP9CQkL/SUlJ/1NTU/9QUFD/UFBQ/1JSUv8lJSX/hISE/319
ff+Kior/v7+//4SEhP+EhIT/yMjI/7+/v/+9vb3/vr6+/76+vv9iYmL/TU1N/2xsbP9hYWH/YGBg/1xcXP+ampr/nJyc/8rKyv+np6f/U1NT/1BQUP9OTk7/
TU1N/1JSUv9PT0//TExM/0RERP87Ozv/UFBQ/1paWv9RUVH/XFxc/6ysrP/BwcH/vr6+/87Ozv/T09P/u7u7/5mZmf+Dg4P/g4OD/4KCgv+EhIT/e3t7/7Gx
sf9wcHD/VFRU/2NjY/9eXl7/WVlZ/0lJSf8UFBT/FRUV/xQUFP8VFRX/FBQU/xISEv8ZGRn/Wlpa/0NDQ/9MTEz/W1tb/w8PD/8uLi7/JiYm/w4ODv8QEBD/
ERER/xgYGP8dHR3/EBAQ/ysrK/8mJib/GBgY/yIiIv8ZGRn/QEBA/2FhYf9sbGz/mJiY/5mZmf9aWlr/Z2dn/1hYWP+CgoL/vLy8/6ioqP+fn5//mpqa/6en
p//Kysr/wsLC/7q6uv+kpKT/pqam/6ysrP+xsbH/n5+f/3Nzc/+Li4v/np6e/42Njf+Hh4f/mZmZ/3Jycv9jY2P/Pj4+/4KCgv9lZWX/S0tL/1BQUP98fHz/
t7e3/7Kysv9sbGz/Ojo6/05OTv9CQkL/LCws/zc3N/85OTn/Ly8v/zg4OP9HR0f/YGBg/1ZWVv9FRUX/YGBg/5SUlP+np6f/r6+v/66urv+enp7/gYGB/4KC
gv+Ghob/gYGB/3t7e/9gYGD/dXV1/9LS0v9kZGT/TExM/11dXf9WVlb/YmJi/0hISP8PDw//FRUV/xQUFP8VFRX/FRUV/wwMDP83Nzf/eXl5/1lZWf+Ghob/
RkZG/zw8PP+CgoL/aWlp/0BAQP81NTX/ICAg/3V1df+Li4v/bm5u/5iYmP8yMjL/Dw8P/x8fH/8eHh7/RkZG/7m5uf+dnZ3/R0dH/1JSUv9BQUH/QUFB/1JS
Uv9XV1f/xMTE/8zMzP/m5ub/yMjI/1dXV/9LS0v/eHh4/5mZmf9paWn/g4OD/7m5uf9TU1P/RkZG/0NDQ/+6urr/4eHh/7i4uP+ysrL/lJSU/29vb/9/f3//
PDw8/15eXv9sbGz/jo6O/3Z2dv90dHT/oqKi/8TExP+IiIj/Pj4+/0NDQ/8xMTH/JiYm/yUlJf8dHR3/FRUV/x4eHv9UVFT/XFxc/1ZWVv9lZWX/cXFx/3Bw
cP92dnb/goKC/4KCgv+Dg4P/jIyM/5ubm/+QkJD/bW1t/2NjY/9lZWX/kZGR/8PDw/+IiIj/c3Nz/09PT/9KSkr/W1tb/z4+Pv8ODg7/FRUV/xQUFP8UFBT/
FhYW/wsLC/9FRUX/bW1t/zMzM/92dnb/AAAA/1RUVP9eXl7/Ozs7/5ubm/96enr/Kysr/3BwcP+zs7P/paWl/4SEhP82Njb/HR0d/x0dHf8hISH/HR0d/6qq
qv+hoaH/YGBg/2BgYP9WVlb/Pz8//zIyMv8vLy//ODg4/2tra/+IiIj/iIiI/5qamv+VlZX/ioqK/5ycnP9ubm7/aWlp/5CQkP99fX3/pqam/4CAgP+jo6P/
19fX/4eHh/9sbGz/cHBw/1FRUf9ISEj/Ojo6/zk5Of9ISEj/ampq/2JiYv+Kior/aGho/4mJif99fX3/cXFx/4WFhf8VFRX/EBAQ/xISEv8nJyf/YWFh/7a2
tv/MzMz/ubm5/4eHh/9gYGD/V1dX/1ZWVv9NTU3/S0tL/0tLS/9OTk7/UlJS/1lZWf9gYGD/VFRU/2xsbP9vb2//dXV1/4aGhv+cnJz/Y2Nj/1paWv98fHz/
kJCQ/zw8PP8PDw//FhYW/xYWFv8TExP/FhYW/wsLC/9QUFD/Li4u/0RERP96enr/Gxsb/2pqav9XV1f/Z2dn/0tLS/9YWFj/Ojo6/0JCQv+hoaH/p6en/5OT
k/+RkZH/ICAg/yIiIv80NDT/GBgY/39/f/+Hh4f/Pz8//0lJSf9/f3//np6e/3x8fP9gYGD/OTk5/zc3N/9ra2v/V1dX/3p6ev/ExMT/0dHR/+Pj4//IyMj/
pqam/9fX1/+/v7//g4OD/5eXl/+/v7//rq6u/5OTk/+2trb/enp6/ygoKP8kJCT/KSkp/ywsLP8nJyf/Kioq/1VVVf9JSUn/MjIy/zc3N/9nZ2f/paWl/6ys
rP98fHz/a2tr/2RkZP+pqan/2NjY/8nJyf93d3f/Pj4+/0tLS/9xcXH/b29v/2ZmZv9mZmb/Xl5e/1tbW/9bW1v/Wlpa/0xMTP9dXV3/b29v/4WFhf+Ghob/
d3d3/2tra/9lZWX/a2tr/1lZWf9bW1v/aGho/y0tLf8SEhL/FxcX/xYWFv8ZGRn/ExMT/xQUFP8YGBj/FRUV/xsbG/9eXl7/QEBA/zAwMP9wcHD/ampq/y4u
Lv9DQ0P/LS0t/2dnZ/9+fn7/qqqq/5CQkP9XV1f/GRkZ/xEREf8qKir/LCws/1FRUf9nZ2f/PDw8/0NDQ/9hYWH/n5+f/3V1df9SUlL/iYmJ/0BAQP88PDz/
U1NT/2BgYP9GRkb/Xl5e/3d3d/9XV1f/QkJC/6mpqf/FxcX/l5eX/3t7e//CwsL/tra2/35+fv+6urr/Tk5O/yEhIf8nJyf/Ghoa/yIiIv8iIiL/HBwc/1VV
Vf9lZWX/MTEx/2hoaP98fHz/s7Oz/6mpqf+wsLD/uLi4/7m5uf+zs7P/qamp/6enp/+wsLD/r6+v/7CwsP+rq6v/oqKi/6Ojo/+cnJz/mpqa/5aWlv+RkZH/
kpKS/4mJif+Hh4f/jY2N/4+Pj/+MjIz/b29v/1FRUf+Dg4P/aWlp/3h4eP9ubm7/dnZ2/yIiIv8UFBT/GBgY/w8PD/9TU1P/QUFB/w8PD/8SEhL/EhIS/wwM
DP8AAAD/AwMD/woKCv8LCwv/AQEB/wkJCf8EBAT/DAwM/xMTE/8NDQ3/HR0d/z4+Pv8yMjL/Nzc3/1tbW/9KSkr/MjIy/ysrK/89PT3/Wlpa/0BAQP85OTn/
KCgo/1FRUf9HR0f/T09P/3h4eP9xcXH/iIiI/1xcXP8eHh7/T09P/0pKSv81NTX/OTk5/2JiYv+dnZ3/pqam/6CgoP+zs7P/vb29/5eXl/+srKz/e3t7/0hI
SP8tLS3/ICAg/xkZGf8aGhr/JCQk/ysrK/9tbW3/cHBw/25ubv+FhYX/r6+v/7e3t/+6urr/u7u7/7m5uf+6urr/vLy8/7y8vP+7u7v/ubm5/7q6uv+8vLz/
u7u7/8HBwf/CwsL/xsbG/7+/v//BwcH/wsLC/8PDw//AwMD/wMDA/76+vv+6urr/tLS0/7e3t/+9vb3/srKy/7m5uf+6urr/h4eH/xISEv8YGBj/FhYW/xIS
Ev9MTEz/Hh4e/zw8PP9paWn/cnJy/3p6ev9QUFD/ZGRk/zs7O/8bGxv/ZWVl/0ZGRv9RUVH/MzMz/zQ0NP8mJib/ICAg/zAwMP+Hh4f/oKCg/8DAwP9vb2//
MTEx/ysrK/+FhYX/lJSU/5GRkf9aWlr/QEBA/0RERP9ISEj/XFxc/6ioqP+Li4v/XFxc/1ZWVv88PDz/SUlJ/3Z2dv9cXFz/OTk5/1BQUP+mpqb/sLCw/5WV
lf/Ly8v/vb29/7e3t/+1tbX/paWl/2JiYv8eHh7/ExMT/xcXF/8UFBT/FBQU/yQkJP96enr/tbW1/5ubm/9ra2v/x8fH/8jIyP/FxcX/xsbG/8TExP/Dw8P/
xMTE/8TExP/ExMT/xMTE/8TExP/Gxsb/x8fH/8fHx//ExMT/wMDA/8XFxf/FxcX/xMTE/8fHx//Hx8f/xMTE/8bGxv/FxcX/xsbG/8nJyf/MzMz/yMjI/8bG
xv/Y2Nj/kJCQ/w0NDf8bGxv/Ghoa/xISEv8/Pz//GBgY/1FRUf+kpKT/mpqa/1RUVP+dnZ3/eHh4/yYmJv9VVVX/f39//3l5ef+bm5v/cHBw/3BwcP9fX1//
ZGRk/39/f/+1tbX/hISE/5WVlf+Kior/ODg4/z09Pf9kZGT/bW1t/3t7e/9ZWVn/ZGRk/2RkZP8xMTH/MDAw/05OTv98fHz/mpqa/66urv/AwMD/2NjY/5WV
lf9RUVH/QUFB/zQ0NP9AQED/Ozs7/1tbW/++vr7/vLy8/56env+Hh4f/mJiY/5qamv9UVFT/PDw8/zc3N/81NTX/Kysr/01NTf9kZGT/XFxc/3Z2dv9jY2P/
0NDQ/8/Pz//Nzc3/zs7O/87Ozv/Pz8//zs7O/8zMzP/Kysr/zMzM/8/Pz//Pz8//z8/P/9DQ0P/Nzc3/zs7O/8vLy//MzMz/zc3N/8rKyv/Kysr/zMzM/8jI
yP/ExMT/yMjI/8jIyP/Hx8f/xcXF/8XFxf/T09P/i4uL/wwMDP8cHBz/Gxsb/xYWFv8gICD/JSUl/0hISP9lZWX/lpaW/5GRkf9aWlr/cXFx/y4uLv9lZWX/
Hx8f/0hISP+srKz/SkpK/2BgYP9TU1P/a2tr/39/f/+oqKj/hISE/7e3t/+wsLD/QUFB/5eXl//Dw8P/np6e/7Gxsf+oqKj/pKSk/6Ojo/+Ojo7/hoaG/4iI
iP94eHj/gYGB/4WFhf92dnb/jY2N/3Nzc/9JSUn/XV1d/1xcXP9RUVH/Xl5e/0JCQv9iYmL/lpaW/56env+ZmZn/iIiI/6Wlpf96enr/jY2N/2FhYf+Pj4//
qamp/4aGhv9eXl7/UlJS/0FBQf9cXFz/ubm5/7u7u/+9vb3/vLy8/7+/v//AwMD/wMDA/8TExP/Gxsb/w8PD/8bGxv/IyMj/xMTE/8fHx//R0dH/0NDQ/8/P
z//Nzc3/z8/P/9HR0f/Q0ND/0NDQ/83Nzf/Nzc3/y8vL/87Ozv/Ozs7/z8/P/8nJyf/X19f/jIyM/wkJCf8aGhr/GBgY/xoaGv8UFBT/EBAQ/x8fH/87Ozv/
Y2Nj/1BQUP9xcXH/iIiI/0pKSv9VVVX/gICA/39/f/9fX1//jo6O/4SEhP9cXFz/gICA/1hYWP9fX1//q6ur/29vb/87Ozv/Jycn/6Kiov/V1dX/ra2t/9DQ
0P/R0dH/0NDQ/8zMzP/Ozs7/zc3N/8jIyP/FxcX/v7+//7q6uv+5ubn/srKy/8DAwP/Jycn/s7Oz/66urv+oqKj/tbW1/5iYmP9FRUX/TU1N/6Ghof+0tLT/
kJCQ/5CQkP+CgoL/fX19/5CQkP+Tk5P/paWl/5WVlf+NjY3/ZGRk/3d3d/+cnJz/uLi4/7W1tf+2trb/uLi4/7i4uP+5ubn/urq6/76+vv+/v7//vb29/8LC
wv+9vb3/vb29/7u7u/+/v7//w8PD/8PDw//Dw8P/xcXF/8bGxv/Gxsb/yMjI/8jIyP/IyMj/ysrK/8zMzP/Pz8//0dHR/8vLy//b29v/i4uL/wcHB/8XFxf/
FRUV/xYWFv8WFhb/FRUV/xISEv8QEBD/DQ0N/xMTE/8ZGRn/Jycn/xEREf8cHBz/Ozs7/yoqKv8gICD/Kysr/y0tLf8ZGRn/Hx8f/yIiIv8YGBj/NTU1/xkZ
Gf8ZGRn/GRkZ/56env/Ozs7/q6ur/8fHx//FxcX/ycnJ/8XFxf/FxcX/x8fH/8LCwv/AwMD/wMDA/7y8vP+7u7v/u7u7/8DAwP/Ly8v/ycnJ/7i4uP+1tbX/
rKys/7Kysv+ampr/X19f/56env/FxcX/l5eX/09PT/9ra2v/Xl5e/5ubm/+vr6//p6en/5OTk/+ioqL/oaGh/6CgoP+/v7//vr6+/7+/v//Dw8P/xcXF/8TE
xP/Hx8f/y8vL/83Nzf/Q0ND/0tLS/8vLy//ExMT/xsbG/8TExP/FxcX/xMTE/8TExP/ExMT/xMTE/8XFxf/BwcH/wcHB/8XFxf/Dw8P/w8PD/8PDw//ExMT/
w8PD/8HBwf/Z2dn/aGho/wgICP8YGBj/FBQU/xQUFP8UFBT/FBQU/xQUFP8WFhb/GBgY/xYWFv8WFhb/EhIS/xcXF/8SEhL/CwsL/xEREf8WFhb/ExMT/xAQ
EP8VFRX/ExMT/xEREf8TExP/ExMT/xQUFP8aGhr/ERER/5SUlP/MzMz/qamp/8nJyf+9vb3/v7+//7m5uf+3t7f/t7e3/7a2tv+5ubn/v7+//76+vv+9vb3/
vb29/7u7u/+9vb3/y8vL/8fHx/+3t7f/vLy8/7Kysv+xsbH/lpaW/62trf/MzMz/ysrK/1xcXP9UVFT/YGBg/3R0dP+Hh4f/e3t7/42Njf+QkJD/iIiI/3Nz
c/9eXl7/urq6/7q6uv+7u7v/u7u7/7q6uv+8vLz/vb29/76+vv/Hx8f/x8fH/8HBwf/IyMj/xsbG/8vLy//MzMz/ysrK/8zMzP/Nzc3/zs7O/83Nzf/Jycn/
ycnJ/8vLy//Ly8v/zMzM/8/Pz//Ozs7/0NDQ/9DQ0P/Nzc3/MDAw/w0NDf8ZGRn/FRUV/xQUFP8UFBT/FBQU/xQUFP8VFRX/FBQU/xQUFP8VFRX/FRUV/xUV
Ff8UFBT/FRUV/xUVFf8VFRX/FxcX/xYWFv8VFRX/FRUV/xUVFf8UFBT/FBQU/xQUFP8aGhr/EhIS/4ODg//Jycn/q6ur/83Nzf/Gxsb/ycnJ/8bGxv/FxcX/
w8PD/8bGxv/ExMT/wMDA/7u7u/+3t7f/s7Oz/7Gxsf+xsbH/vr6+/7+/v/+oqKj/p6en/6SkpP+ZmZn/lJSU/6urq//Hx8f/0tLS/6SkpP9CQkL/QUFB/1ZW
Vv+np6f/YGBg/3p6ev+/v7//ZWVl/1JSUv9RUVH/wcHB/8HBwf/AwMD/wMDA/7+/v/++vr7/wMDA/8PDw//CwsL/wcHB/8bGxv/ExMT/x8fH/8fHx//Hx8f/
xcXF/8fHx//Jycn/yMjI/8nJyf/Ly8v/zc3N/8vLy//Ly8v/zMzM/9LS0v/T09P/0dHR/87Ozv/T09P/R0dH/wsLC/8XFxf/FBQU/xQUFP8UFBT/FhYW/xUV
Ff8VFRX/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8bGxv/FxcX/4KCgv/Hx8f/
q6ur/8XFxf/CwsL/ysrK/87Ozv/Nzc3/xcXF/8LCwv/Dw8P/wcHB/7+/v/++vr7/vb29/729vf+5ubn/urq6/7q6uv+2trb/qamp/6enp/+lpaX/np6e/6Ki
ov/Gxsb/y8vL/8fHx/9sbGz/ODg4/3h4eP+2trb/bm5u/3p6ev+UlJT/jo6O/1VVVf9ZWVn/xsbG/8jIyP/Jycn/yMjI/8jIyP/IyMj/x8fH/8bGxv/Kysr/
zMzM/83Nzf/Kysr/yMjI/8rKyv/MzMz/zMzM/8vLy//Ozs7/zs7O/8/Pz//Nzc3/zc3N/83Nzf/Kysr/y8vL/8zMzP/Pz8//w8PD/7m5uf/j4+P/oqKi/w8P
D/8WFhb/FBQU/xQUFP8VFRX/FhYW/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/
FBQU/xQUFP8YGBj/EBAQ/5GRkf/FxcX/qqqq/9fX1//Nzc3/0tLS/9LS0v/Ozs7/zc3N/8jIyP/ExMT/wsLC/76+vv+8vLz/ubm5/7m5uf+3t7f/tra2/7Ky
sv+ysrL/sLCw/6+vr/+rq6v/qamp/6Kiov+tra3/0dHR/8fHx//Jycn/cXFx/09PT/9zc3P/dHR0/0BAQP9RUVH/cnJy/15eXv9MTEz/wMDA/8HBwf/AwMD/
wcHB/8PDw//FxcX/xMTE/8PDw//IyMj/wcHB/8LCwv/IyMj/wsLC/8nJyf/Nzc3/zs7O/9DQ0P/S0tL/1dXV/9LS0v/U1NT/1NTU/9TU1P/V1dX/09PT/9LS
0v/R0dH/x8fH/9DQ0P/o6Oj/b29v/wgICP8XFxf/FBQU/xUVFf8YGBj/FRUV/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8VFRX/FRUV/xUVFf8UFBT/
FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8aGhr/FhYW/4+Pj//FxcX/sbGx/9nZ2f/MzMz/yMjI/87Ozv/Pz8//z8/P/8/Pz//Ozs7/zs7O/8zM
zP/Kysr/xcXF/8DAwP+8vLz/u7u7/7i4uP+1tbX/sbGx/6qqqv+urq7/qqqq/5+fn/+ampr/qKio/5iYmP+Xl5f/vb29/5+fn/+Tk5P/hISE/zo6Ov9ERET/
R0dH/0lJSf9ISEj/urq6/7m5uf+6urr/vb29/7+/v/+5ubn/w8PD/8jIyP/Kysr/ubm5/729vf/S0tL/y8vL/8rKyv/Ly8v/ysrK/8vLy//MzMz/y8vL/8zM
zP/Nzc3/zs7O/9LS0v/T09P/0NDQ/87Ozv/S0tL/0tLS/+Li4v+0tLT/ExMT/xISEv8UFBT/FBQU/xUVFf8VFRX/FhYW/xUVFf8UFBT/FBQU/xQUFP8UFBT/
FBQU/xQUFP8WFhb/FxcX/xgYGP8WFhb/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/ExMT/xQUFP8dHR3/Gxsb/4+Pj//ExMT/uLi4/83Nzf/CwsL/vb29/8PD
w//CwsL/wsLC/8HBwf/BwcH/w8PD/8TExP/Dw8P/xMTE/8PDw//Dw8P/vb29/8LCwv/AwMD/wMDA/729vf+2trb/urq6/7W1tf+urq7/rKys/2JiYv8hISH/
gYGB/7S0tP+Ojo7/srKy/2RkZP9BQUH/ODg4/1VVVf9KSkr/vr6+/8LCwv/Dw8P/vr6+/7+/v//Hx8f/wcHB/7CwsP/Dw8P/rKys/6ampv+zs7P/vr6+/8rK
yv/S0tL/09PT/9PT0//X19f/2tra/9vb2//b29v/3Nzc/9jY2P/U1NT/1NTU/9TU1P/Q0ND/1NTU/97e3v9MTEz/BgYG/x8fH/8hISH/Hh4e/xcXF/8UFBT/
FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8VFRX/FxcX/xcXF/8XFxf/FhYW/xQUFP8UFBT/FBQU/xQUFP8WFhb/FhYW/xYWFv8kJCT/HR0d/5GR
kf/CwsL/ubm5/8zMzP/ExMT/vr6+/8bGxv/FxcX/wsLC/8DAwP+8vLz/u7u7/7y8vP+6urr/urq6/7m5uf+8vLz/u7u7/7i4uP+2trb/tLS0/7S0tP+wsLD/
tLS0/7Gxsf+rq6v/srKy/6Ojo/8qKir/ioqK/9nZ2f+BgYH/k5OT/5WVlf+IiIj/hoaG/6+vr/+2trb/vLy8/7+/v/+7u7v/vb29/8TExP/Nzc3/kpKS/zY2
Nv8+Pj7/RERE/ysrK/8rKyv/QkJC/0VFRf9fX1//V1dX/1RUVP9wcHD/dnZ2/46Ojv+ioqL/nZ2d/7Ozs//Gxsb/u7u7/8PDw//Ozs7/2tra/+bm5v9VVVX/
FRUV/ysrK/8fHx//FRUV/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8TExP/FBQU/xQUFP8UFBT/FBQU/xYW
Fv8aGhr/Ghoa/xgYGP8kJCT/Gxsb/5GRkf+1tbX/ubm5/9PT0//Ly8v/x8fH/8XFxf/Hx8f/x8fH/8TExP/Dw8P/wsLC/8DAwP/AwMD/vLy8/7i4uP+3t7f/
tbW1/7W1tf+1tbX/tLS0/7S0tP+1tbX/rq6u/6ysrP+rq6v/qamp/6ysrP+Hh4f/YWFh/4ODg/+QkJD/oqKi/6Wlpf+ampr/y8vL/5aWlv+Wlpb/sbGx/7Gx
sf+6urr/zc3N/7+/v//Jycn/d3d3/xMTE/8ZGRn/HBwc/xwcHP8dHR3/IyMj/ygoKP8UFBT/Gxsb/yQkJP8rKyv/Ojo6/y8vL/85OTn/NTU1/y0tLf8zMzP/
KCgo/zAwMP9CQkL/X19f/2lpaf9QUFD/KSkp/xcXF/8RERH/FBQU/xUVFf8UFBT/FRUV/xYWFv8WFhb/FhYW/xUVFf8UFBT/FBQU/xQUFP8UFBT/FBQU/xQU
FP8UFBT/FBQU/xQUFP8UFBT/FBQU/xcXF/8bGxv/Ghoa/xgYGP8lJSX/HBwc/4qKiv+jo6P/rq6u/87Ozv/Gxsb/wsLC/8jIyP/Jycn/x8fH/8DAwP++vr7/
x8fH/8bGxv/Gxsb/wsLC/7+/v//AwMD/vb29/7u7u/+7u7v/vLy8/76+vv+5ubn/t7e3/7a2tv+3t7f/tLS0/7Gxsf+1tbX/a2tr/zQ0NP9xcXH/iYmJ/4iI
iP99fX3/0dHR/8TExP+/v7//a2tr/2tra/+BgYH/m5ub/4CAgP98fHz/YWFh/zExMf8sLCz/JCQk/xAQEP8XFxf/HR0d/x0dHf8jIyP/Jycn/yYmJv8rKyv/
OTk5/zExMf8yMjL/PT09/zMzM/8eHh7/JiYm/yQkJP8hISH/JiYm/yUlJf8iIiL/FBQU/xUVFf8YGBj/FxcX/xYWFv8WFhb/FxcX/xgYGP8XFxf/FRUV/xQU
FP8UFBT/FBQU/xUVFf8VFRX/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FhYW/xcXF/8bGxv/GRkZ/xkZGf8lJSX/Ghoa/42Njf9tbW3/lpaW/9LS0v/ExMT/
wMDA/8PDw//Hx8f/xMTE/8PDw//CwsL/w8PD/8LCwv/CwsL/wcHB/7+/v/+/v7//vr6+/729vf+9vb3/vb29/7u7u/+4uLj/wMDA/7m5uf+/v7//v7+//7y8
vP+2trb/s7Oz/2dnZ/+IiIj/cnJy/2RkZP+JiYn/nZ2d/5qamv/j4+P/UlJS/0pKSv9NTU3/WFhY/05OTv9UVFT/cnJy/2xsbP94eHj/dXV1/2NjY/8zMzP/
Ghoa/yEhIf8rKyv/LS0t/yAgIP8hISH/ISEh/x0dHf8iIiL/ISEh/yUlJf8iIiL/IiIi/yMjI/8oKCj/JiYm/yUlJf8WFhb/Ghoa/xsbG/8ZGRn/FxcX/xkZ
Gf8aGhr/GRkZ/xYWFv8UFBT/FBQU/xUVFf8VFRX/FRUV/xQUFP8VFRX/FBQU/xQUFP8UFBT/FBQU/xQUFP8VFRX/FxcX/xgYGP8cHBz/GRkZ/xkZGf8kJCT/
Hh4e/3p6ev8nJyf/d3d3/9ra2v/Jycn/yMjI/8XFxf/Gxsb/xMTE/8TExP/FxcX/xcXF/8PDw//CwsL/v7+//729vf+7u7v/vLy8/729vf+4uLj/uLi4/7a2
tv+1tbX/t7e3/7Gxsf+urq7/rq6u/6ysrP+tra3/r6+v/5WVlf+JiYn/YGBg/zIyMv+Li4v/bGxs/2NjY/+IiIj/Ozs7/zk5Of9AQED/R0dH/z4+Pv8/Pz//
PT09/0tLS/9lZWX/ZWVl/1hYWP+JiYn/Jycn/y4uLv89PT3/MTEx/yQkJP8uLi7/Kioq/xkZGf8gICD/Kysr/yMjI/8nJyf/JiYm/yIiIv8jIyP/Hh4e/xsb
G/8aGhr/HBwc/xgYGP8WFhb/FxcX/xkZGf8YGBj/FBQU/xQUFP8UFBT/FRUV/xUVFf8VFRX/FRUV/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8VFRX/
FxcX/xkZGf8bGxv/GBgY/xoaGv8hISH/IyMj/yUlJf8XFxf/j4+P/93d3f/Jycn/tLS0/8bGxv/MzMz/ysrK/8rKyv/Kysr/ycnJ/8jIyP/ExMT/xMTE/8LC
wv/AwMD/v7+//729vf+7u7v/ubm5/7e3t/+3t7f/tra2/7S0tP+oqKj/paWl/6Wlpf+ioqL/np6e/5ycnP+fn5//TU1N/yIiIv9tbW3/fHx8/2tra/93d3f/
QUFB/0NDQ/9KSkr/RUVF/0JCQv86Ojr/MTEx/0VFRf9ISEj/SUlJ/11dXf+FhYX/Jycn/zMzM/8zMzP/KCgo/yIiIv8jIyP/JSUl/yUlJf8pKSn/MDAw/yYm
Jv8qKir/KSkp/yoqKv8pKSn/KCgo/yEhIf8ZGRn/GRkZ/xgYGP8WFhb/FxcX/xQUFP8UFBT/FBQU/xMTE/8UFBT/FRUV/xUVFf8VFRX/FRUV/xUVFf8UFBT/
FBQU/xQUFP8UFBT/FBQU/xUVFf8XFxf/FxcX/xsbG/8aGhr/FxcX/xwcHP8hISH/Hh4e/x0dHf8bGxv/oKCg/9TU1P/CwsL/p6en/8bGxv/Dw8P/xcXF/8zM
zP/Nzc3/x8fH/8LCwv/FxcX/w8PD/8LCwv/BwcH/wMDA/8LCwv/BwcH/wcHB/7+/v/+/v7//vb29/7y8vP+5ubn/rq6u/6enp/+kpKT/oaGh/5+fn/+ioqL/
WFhY/yoqKv9CQkL/goKC/3l5ef+AgID/fHx8/3t7e/92dnb/c3Nz/3Fxcf9iYmL/TExM/29vb/9gYGD/U1NT/5KSkv9qamr/KCgo/y4uLv8nJyf/LCws/y0t
Lf8tLS3/JSUl/yUlJf8oKCj/Kioq/yoqKv8iIiL/JSUl/ysrK/8oKCj/JiYm/yIiIv8cHBz/Ghoa/xUVFf8WFhb/FhYW/xYWFv8UFBT/FBQU/xQUFP8UFBT/
FRUV/xUVFf8VFRX/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xYWFv8XFxf/GBgY/xsbG/8ZGRn/FxcX/xwcHP8jIyP/Hh4e/xoaGv8iIiL/srKy/9PT
0//Kysr/zs7O/8PDw/+6urr/ubm5/8TExP/ExMT/xMTE/8HBwf/CwsL/wMDA/76+vv++vr7/ubm5/729vf++vr7/v7+//8LCwv/BwcH/vLy8/7y8vP+7u7v/
tLS0/6ioqP+rq6v/qqqq/6mpqf+mpqb/m5ub/0xMTP8wMDD/ZmZm/4KCgv+AgID/e3t7/3t7e/94eHj/hYWF/42Njf98fHz/dnZ2/39/f/+CgoL/qqqq/4aG
hv9hYWH/Jycn/zU1Nf8wMDD/NjY2/y4uLv8zMzP/Jycn/yQkJP8kJCT/LCws/zY2Nv82Njb/MDAw/zAwMP80NDT/MTEx/yUlJf8aGhr/FxcX/xYWFv8WFhb/
FhYW/xYWFv8UFBT/FBQU/xQUFP8UFBT/FRUV/xUVFf8VFRX/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FRUV/xcXF/8XFxf/GRkZ/xsbG/8ZGRn/FxcX/x4e
Hv8jIyP/Hh4e/xkZGf80NDT/w8PD/9LS0v/Nzc3/y8vL/76+vv/Dw8P/ycnJ/8vLy//FxcX/w8PD/8PDw//CwsL/w8PD/8LCwv/BwcH/v7+//729vf++vr7/
vLy8/7q6uv+4uLj/tra2/7W1tf+zs7P/r6+v/6mpqf+lpaX/o6Oj/6CgoP+dnZ3/oqKi/4+Pj/89PT3/QEBA/3h4eP9xcXH/cHBw/3R0dP9sbGz/cHBw/3t7
e/9xcXH/bW1t/2tra/+ampr/q6ur/4eHh/9OTk7/Hx8f/ygoKP8pKSn/MTEx/zQ0NP8sLCz/IiIi/ysrK/8sLCz/KSkp/y0tLf81NTX/Ojo6/zMzM/8tLS3/
Jycn/yAgIP8aGhr/FhYW/xcXF/8VFRX/FBQU/xQUFP8UFBT/FBQU/xQUFP8WFhb/FhYW/xUVFf8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FhYW/xgY
GP8XFxf/GRkZ/xwcHP8ZGRn/GBgY/x8fH/8iIiL/ICAg/xQUFP8+Pj7/1tbW/9PT0//Q0ND/09PT/8bGxv/Gxsb/0NDQ/8/Pz//Jycn/ysrK/8rKyv/IyMj/
x8fH/8XFxf/FxcX/w8PD/7+/v/+/v7//vb29/7q6uv+2trb/t7e3/7a2tv+0tLT/s7Oz/7Kysv+fn5//oqKi/6Kiov+enp7/l5eX/6Ghof92dnb/JiYm/1BQ
UP9jY2P/cXFx/3V1df9ra2v/aWlp/21tbf9iYmL/WVlZ/4KCgv+pqan/oaGh/1tbW/8TExP/ICAg/x0dHf8fHx//ICAg/yMjI/8jIyP/IiIi/yIiIv8mJib/
Jycn/yYmJv8nJyf/IyMj/yIiIv8gICD/ICAg/x8fH/8aGhr/FxcX/xUVFf8UFBT/FBQU/xQUFP8UFBT/FBQU/xYWFv8YGBj/FhYW/xQUFP8UFBT/FBQU/xQU
FP8UFBT/FBQU/xMTE/8VFRX/GRkZ/xcXF/8XFxf/Ghoa/x0dHf8ZGRn/GRkZ/yEhIf8jIyP/ICAg/w8PD/9WVlb/3d3d/83Nzf/Pz8//z8/P/8vLy//IyMj/
z8/P/8/Pz//Ozs7/zs7O/9LS0v/R0dH/z8/P/9DQ0P/R0dH/0dHR/9DQ0P/Nzc3/ycnJ/8bGxv/ExMT/wsLC/76+vv++vr7/vb29/7y8vP+/v7//vLy8/6+v
r/+wsLD/ra2t/6Kiov+mpqb/Y2Nj/y8vL/9gYGD/XV1d/19fX/9hYWH/YWFh/2RkZP9aWlr/e3t7/4+Pj/+Xl5f/lpaW/05OTv8TExP/Gxsb/xwcHP8eHh7/
ISEh/yAgIP8dHR3/JCQk/ycnJ/8fHx//IyMj/yMjI/8hISH/ISEh/yEhIf8fHx//KCgo/x8fH/8XFxf/FhYW/xQUFP8UFBT/FBQU/xQUFP8UFBT/FxcX/xoa
Gv8XFxf/FRUV/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xYWFv8aGhr/GBgY/xcXF/8XFxf/Ghoa/xwcHP8ZGRn/GRkZ/yAgIP8jIyP/JSUl/w4ODv9vb2//
4+Pj/9HR0f/T09P/09PT/8vLy//ExMT/zc3N/8rKyv/Ly8v/ycnJ/8vLy//Nzc3/zs7O/83Nzf/Ly8v/zMzM/8zMzP/Jycn/y8vL/8vLy//Nzc3/zs7O/87O
zv/Pz8//zMzM/8vLy//R0dH/xsbG/729vf/Hx8f/ysrK/8HBwf+1tbX/srKy/0VFRf9GRkb/
]==]
    local W, H = 96, 96
    local function b64val(c)
        local b = string.byte(c)
        if not b then return nil end
        if b >= 65 and b <= 90 then return b - 65 end
        if b >= 97 and b <= 122 then return b - 97 + 26 end
        if b >= 48 and b <= 57 then return b - 48 + 52 end
        if b == 43 then return 62 end
        if b == 47 then return 63 end
        return nil
    end
    local function decode(s)
        local out = {}
        local count = 0
        local acc, bits = 0, 0
        for i = 1, #s do
            local v = b64val(string.sub(s, i, i))
            if v then
                acc = acc * 64 + v
                bits = bits + 6
                if bits >= 8 then
                    bits = bits - 8
                    local pow = 2 ^ bits
                    count = count + 1
                    out[count] = string.char(math.floor(acc / pow) % 256)
                    acc = acc % pow
                end
            end
        end
        return table.concat(out)
    end
    local okAll, content = pcall(function()
        if not buffer or type(buffer.fromstring) ~= "function" then
            return nil
        end
        local AssetService = game:GetService("AssetService")
        if not AssetService or type(AssetService.CreateEditableImage) ~= "function" then
            return nil
        end
        local raw = decode(B64)
        if #raw < W * H * 4 then
            return nil
        end
        local img = AssetService:CreateEditableImage({ Size = Vector2.new(W, H) })
        if not img then
            return nil
        end
        local buf = buffer.fromstring(string.sub(raw, 1, W * H * 4))
        local wrote = pcall(function()
            img:WritePixelsBuffer(Vector2.zero, Vector2.new(W, H), buf)
        end)
        if not wrote then
            return nil
        end
        if Content and type(Content.fromObject) == "function" then
            return Content.fromObject(img)
        end
        if ImageContent and type(ImageContent.fromObject) == "function" then
            return ImageContent.fromObject(img)
        end
        return nil
    end)
    if not okAll or not content then
        return false
    end
    local okApply = pcall(function()
        logoImg.ImageContent = content
        logoImg.Visible = true
        floatImg.ImageContent = content
        floatImg.Visible = true
    end)
    if not okApply then
        return false
    end
    if logoText then pcall(function() logoText.Visible = false end) end
    if floatButton then pcall(function() floatButton.Text = "" end) end
    return true
end

