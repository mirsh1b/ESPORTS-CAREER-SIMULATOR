## Painted marks and print. Compact single-stroke Cyrillic alphabet used at
## fridge-note size where full labels would add a separate viewport per prop.
extends RefCounted

const STROKE:={
	"А":"M0 10 3.5 0 7 10M1.3 6.4H5.7",
	"Б":"M7 0H0V10H4.4Q7 10 7 7.3T4.4 4.7H0",
	"В":"M0 0H4Q6.5 0 6.5 2.4T4 4.9H0M4 4.9Q7 4.9 7 7.5T4 10H0V0",
	"Г":"M0 10V0H7",
	"Д":"M.2 9Q1.5 7 1.5 0H6V9M-.5 11V9H7V11",
	"Е":"M7 0H0V10H7M0 5H5.5",
	"Ж":"M0 0 3.5 5 0 10M3.5 0V10M7 0 3.5 5 7 10",
	"З":"M0 1Q1 0 3.5 0 6.5 0 6.5 2.5T4 5H2M4 5Q7 5 7 7.5T3.5 10Q1 10 0 9",
	"И":"M0 0V10L7 0V10",
	"Й":"M0 0V10L7 0V10M2 -2Q3.5 -.55 5 -2",
	"К":"M0 0V10M7 0 0 5 7 10",
	"Л":"M0 10Q1.5 10 1.5 8L2 0H7V10",
	"М":"M0 10V0L3.5 6 7 0V10",
	"Н":"M0 0V10M7 0V10M0 5H7",
	"О":"M0 3.5Q0 0 3.5 0T7 3.5V6.5Q7 10 3.5 10T0 6.5Z",
	"П":"M0 10V0H7V10",
	"Р":"M0 10V0H4Q7 0 7 2.7T4 5.4H0",
	"С":"M6.7 1Q6 0 3.5 0 0 0 0 3.5V6.5Q0 10 3.5 10 6 10 6.7 9",
	"Т":"M0 0H7M3.5 0V10",
	"У":"M0 0 3.5 6M7 0 1.5 10",
	"Ф":"M3.5 0V10M0 5Q0 1.5 3.5 1.5T7 5 3.5 8.5 0 5",
	"Х":"M0 0 7 10M7 0 0 10",
	"Ц":"M0 0V10H7V0M7 10V11",
	"Ч":"M0 0V4Q0 6 2 6H7M7 0V10",
	"Ш":"M0 0V10H7V0M3.5 0V10",
	"Ы":"M0 0V10H2.5Q4.5 10 4.5 7.3T2.5 4.7H0M7 0V10",
	"Ь":"M0 0V10H4.4Q7 10 7 7.3T4.4 4.7H0",
	"Ю":"M0 0V10M0 5H2.5M2.5 2.4Q2.5 0 4.75 0T7 2.4V7.6Q7 10 4.75 10T2.5 7.6Z",
	"Я":"M7 10V0H2.5Q0 0 0 2.5T2.5 5H7M4 5 0 10",
	"0":"M0 3Q0 0 3.5 0T7 3V7Q7 10 3.5 10T0 7Z",
	"1":"M1 2.5 4.2 0V10M1 10H7",
	"2":"M0 2.8Q0 0 3.5 0T7 2.8Q7 4 5.5 5L0 10H7",
	"3":"M0 0H7L3 4H4Q7 4 7 7T4 10Q1 10 0 9",
	"4":"M5.5 10V0L0 6.5H7",
	"5":"M7 0H1L.5 4.6H4Q7 4.6 7 7.3T4 10Q1 10 0 9",
	"6":"M6 0Q0 .2 0 6.5T7 7Q7 4 4 4H.5",
	"7":"M0 0H7L2 10",
	"8":"M.5 2.5Q.5 0 3.5 0T6.5 2.5 3.5 5 .5 2.5M0 7.5Q0 5 3.5 5T7 7.5 3.5 10 0 7.5",
	"9":"M1 10Q7 9.8 7 3.5T0 3Q0 6 3.5 6H7",
	":":"M3.5 2V3M3.5 7V8",
	"−":"M0 5H7",
	"°":"M1 1Q1 -1 3 -1T5 1 3 3 1 1",
	".":"M3.5 9V10",
	"/":"M0 10 7 0",
	"•":"M3.5 4V6",
}

static func ink(copy:String,x:float,y:float,w:float,h:float,pen:String,weight:float=1.5,lean:float=0.,space:float=3.1) -> String:
	var advance:=7.+space
	var sx:=w/maxf(copy.length()*advance-space,.1)
	var result:='<g transform="translate(%f %f) skewX(%f) scale(%f %f)" fill="none" stroke="#%s" stroke-width="%f" stroke-linecap="round" stroke-linejoin="round">'%[x,y,lean,sx,h*.1,pen,weight]
	for j in copy.length():
		if STROKE.has(copy[j]):
			result+='<path transform="translate(%f 0)" d="%s"/>'%[advance*j,STROKE[copy[j]]]
	return result+'</g>'

static func block(copy:String,pen:String) -> Dictionary:
	var lines:=copy.split("\n")
	var longest:=0
	for line in lines:
		longest=maxi(longest,line.length())
	var wide:=maxi(48,31*longest+16)
	var high:=54*lines.size()+8
	var s:='<svg width="%d" height="%d" xmlns="http://www.w3.org/2000/svg">'%[wide,high]
	for i in lines.size():
		var length:=31*lines[i].length()-6
		s+=ink(lines[i],.5*(wide-length),11+54*i,length,34,pen,1.42,-3. if lines.size()>1 else 0.)
	return {"svg":s+"</svg>","ratio":float(wide)/high,"rows":lines.size()}
