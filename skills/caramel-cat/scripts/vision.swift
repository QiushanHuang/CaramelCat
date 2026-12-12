import Vision
import CoreImage
import ImageIO
import Foundation

let directory = URL(fileURLWithPath: "masks", isDirectory: true)
let context = CIContext(options:[.workingColorSpace: NSNull(), .cacheIntermediates: false])
let files = try FileManager.default.contentsOfDirectory(at:URL(fileURLWithPath:"inputs", isDirectory:true), includingPropertiesForKeys:nil,options:.skipsHiddenFiles).filter{["png","jpg","jpeg"].contains($0.pathExtension.lowercased())}.sorted{ $0.lastPathComponent < $1.lastPathComponent}

func make(_ n:Int) throws {
 let id=String(format:"%02d",n)
 let url=files[n-1]
 let src=CGImageSourceCreateWithURL(url as CFURL,nil)!
 let prop=CGImageSourceCopyPropertiesAtIndex(src,0,nil) as! [String:Any]
 let orient=prop[kCGImagePropertyOrientation as String] as? Int ?? 1
 let nativeW=prop[(orient>=5 ? kCGImagePropertyPixelHeight : kCGImagePropertyPixelWidth) as String] as! Int
 let nativeH=prop[(orient>=5 ? kCGImagePropertyPixelWidth : kCGImagePropertyPixelHeight) as String] as! Int
 let options: [CFString:Any] = [kCGImageSourceCreateThumbnailFromImageAlways:true, kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:min(max(nativeW,nativeH),4600)]
 let source=CGImageSourceCreateThumbnailAtIndex(src,0,options as CFDictionary)!
 let line=try String(contentsOf:directory.appendingPathComponent("crop.txt"), encoding:.utf8).split(separator:"\n").first{$0.hasPrefix(id+" ")}!
 let values=line.split(separator:" ").compactMap {Double($0)}
 let norm=[Double(source.width),Double(source.height),Double(source.width),Double(source.height)]
 let box=zip(Array(values[1...4]),norm).map {$0.0 * $0.1 / 100}
 let rect=CGRect(x:box[0],y:box[1],width:box[2]-box[0],height:box[3]-box[1]).integral
 let image=source.cropping(to:rect)!
 let request=VNGenerateForegroundInstanceMaskRequest()
 let handler=VNImageRequestHandler(cgImage:image, options:[:])
 try handler.perform([request])
 guard let result=request.results?.first,!result.allInstances.isEmpty else {print("Failed",id,"empty foreground");return}
 let mask=result.instanceMask
 CVPixelBufferLockBaseAddress(mask,.readOnly)
 let mw=CVPixelBufferGetWidth(mask)
 let mh=CVPixelBufferGetHeight(mask)
 let pointX = Int((values[5]*Double(source.width)/100-rect.minX)/rect.width*Double(mw))
 let pointY = Int((values[6]*Double(source.height)/100-rect.minY)/rect.height*Double(mh))
 var counts=[Int:Int]()
 for y in max(0,pointY-10)...min(mh-1,pointY+10) {
  let row=CVPixelBufferGetBaseAddress(mask)!.advanced(by:y*CVPixelBufferGetBytesPerRow(mask)).assumingMemoryBound(to:UInt8.self)
  for x in max(0,pointX-10)...min(mw-1,pointX+10) { counts[Int(row[x]),default:0]+=1 }
 }
 CVPixelBufferUnlockBaseAddress(mask,.readOnly)
 guard counts.contains(where: { $0.key>0 && $0.value>0 }) || values.count>7 else {print("No foreground at seed",id);return}
 let selected = values.count>7 ? IndexSet(values.dropFirst(7).map{Int($0)}) : (counts.filter{$0.key>0}.max{$0.value<$1.value}.map{IndexSet(integer:$0.key)} ?? result.allInstances)
 print(id,url.lastPathComponent,orient,source.width,source.height,rect,Array(result.allInstances),counts,"->",Array(selected))
 let scaled = try result.generateScaledMaskForImage(forInstances:selected,from:handler)
 let ci=CIImage(cvPixelBuffer:scaled,options:[.colorSpace:NSNull()])
 let output=directory.appendingPathComponent("\(id)-mask.png")
 try context.writePNGRepresentation(of:ci,to:output,format:.L8,colorSpace:CGColorSpaceCreateDeviceGray())
 let sx=Double(nativeW)/Double(source.width)
 let sy=Double(nativeH)/Double(source.height)
 let xx=Int(round(rect.minX*sx)), yy=Int(round(rect.minY*sy))
 let wh="\(Int(round(rect.maxX*sx))-xx)x\(Int(round(rect.maxY*sy))-yy)"
 let geometry="\(wh)+\(xx)+\(yy)"
 try [url.lastPathComponent,geometry,wh].joined(separator:"\n").appending("\n").write(to:directory.appendingPathComponent("\(id)-geometry.txt"),atomically:true,encoding:.utf8)
}
for arg in CommandLine.arguments.dropFirst() {
 guard let n=Int(arg), n>0,n<=files.count else {exit(2)}; try make(n)
}
