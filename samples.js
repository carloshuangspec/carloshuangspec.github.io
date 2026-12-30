const sampleFrames = [
  {
    "rating": 3,
    "time": "10:00:00",
    "reason": "相近连拍另有优选",
    "style": "人像柔光",
    "xml": "<x:xmpmeta xmlns:x=\"adobe:ns:meta/\">\n  <rdf:RDF xmlns:rdf=\"http://www.w3.org/1999/02/22-rdf-syntax-ns#\">\n    <rdf:Description rdf:about=\"\" xmlns:xmp=\"http://ns.adobe.com/xap/1.0/\" xmp:Rating=\"5\" xmlns:crs=\"http://ns.adobe.com/camera-raw-settings/1.0/\" crs:WhiteBalance=\"As Shot\" crs:Exposure2012=\"0.05\" crs:Contrast2012=\"3\" crs:Highlights2012=\"-23\" crs:Shadows2012=\"12\" crs:Whites2012=\"2\" crs:Blacks2012=\"-7\" crs:Texture=\"-3\" crs:Clarity2012=\"-5\" crs:Dehaze=\"0\" crs:Vibrance=\"5\" crs:Saturation=\"-2\" crs:HueAdjustmentBlue=\"-3\" crs:SaturationAdjustmentBlue=\"-3\" crs:SaturationAdjustmentOrange=\"-4\" crs:LuminanceAdjustmentOrange=\"7\" crs:HueAdjustmentGreen=\"3\" crs:SaturationAdjustmentGreen=\"-5\" crs:LuminanceAdjustmentBlue=\"-2\" crs:SplitToningShadowHue=\"218\" crs:SplitToningShadowSaturation=\"6\" crs:SplitToningHighlightHue=\"38\" crs:SplitToningHighlightSaturation=\"6\" crs:SplitToningBalance=\"8\" crs:ColorGradeBlending=\"58\" crs:ColorGradeMidtoneHue=\"35\" crs:ColorGradeMidtoneSat=\"2\" crs:Sharpness=\"32\" crs:SharpenEdgeMasking=\"68\" crs:LuminanceSmoothing=\"0\" crs:AutoLateralCA=\"1\" crs:ToneCurveName2012=\"Custom\" crs:Version=\"16.0\" crs:ProcessVersion=\"15.4\" crs:HasSettings=\"True\" crs:AlreadyApplied=\"False\">\n      <crs:ToneCurvePV2012>\n        <rdf:Seq>\n          <rdf:li>0, 2</rdf:li>\n          <rdf:li>48, 45</rdf:li>\n          <rdf:li>118, 119</rdf:li>\n          <rdf:li>195, 196</rdf:li>\n          <rdf:li>255, 252</rdf:li>\n        </rdf:Seq>\n      </crs:ToneCurvePV2012>\n      <crs:ToneCurvePV2012Red>\n        <rdf:Seq>\n          <rdf:li>0, 0</rdf:li>\n          <rdf:li>54, 53</rdf:li>\n          <rdf:li>193, 195</rdf:li>\n          <rdf:li>255, 255</rdf:li>\n        </rdf:Seq>\n      </crs:ToneCurvePV2012Red>\n      <crs:ToneCurvePV2012Green>\n        <rdf:Seq>\n          <rdf:li>0, 0</rdf:li>\n          <rdf:li>58, 59</rdf:li>\n          <rdf:li>192, 192</rdf:li>\n          <rdf:li>255, 255</rdf:li>\n        </rdf:Seq>\n      </crs:ToneCurvePV2012Green>\n      <crs:ToneCurvePV2012Blue>\n        <rdf:Seq>\n          <rdf:li>0, 2</rdf:li>\n          <rdf:li>52, 53</rdf:li>\n          <rdf:li>198, 196</rdf:li>\n          <rdf:li>255, 254</rdf:li>\n        </rdf:Seq>\n      </crs:ToneCurvePV2012Blue>\n    </rdf:Description>\n  </rdf:RDF>\n</x:xmpmeta>"
  },
  {
    "rating": 5,
    "time": "10:00:01",
    "reason": "连拍优选",
    "style": "人像柔光",
    "xml": "<x:xmpmeta xmlns:x=\"adobe:ns:meta/\">\n  <rdf:RDF xmlns:rdf=\"http://www.w3.org/1999/02/22-rdf-syntax-ns#\">\n    <rdf:Description rdf:about=\"\" xmlns:xmp=\"http://ns.adobe.com/xap/1.0/\" xmp:Rating=\"5\" xmlns:crs=\"http://ns.adobe.com/camera-raw-settings/1.0/\" crs:WhiteBalance=\"As Shot\" crs:Exposure2012=\"0.05\" crs:Contrast2012=\"3\" crs:Highlights2012=\"-23\" crs:Shadows2012=\"12\" crs:Whites2012=\"2\" crs:Blacks2012=\"-7\" crs:Texture=\"-3\" crs:Clarity2012=\"-5\" crs:Dehaze=\"0\" crs:Vibrance=\"5\" crs:Saturation=\"-2\" crs:HueAdjustmentBlue=\"-3\" crs:SaturationAdjustmentBlue=\"-3\" crs:SaturationAdjustmentOrange=\"-4\" crs:LuminanceAdjustmentOrange=\"7\" crs:HueAdjustmentGreen=\"3\" crs:SaturationAdjustmentGreen=\"-5\" crs:LuminanceAdjustmentBlue=\"-2\" crs:SplitToningShadowHue=\"218\" crs:SplitToningShadowSaturation=\"6\" crs:SplitToningHighlightHue=\"38\" crs:SplitToningHighlightSaturation=\"6\" crs:SplitToningBalance=\"8\" crs:ColorGradeBlending=\"58\" crs:ColorGradeMidtoneHue=\"35\" crs:ColorGradeMidtoneSat=\"2\" crs:Sharpness=\"32\" crs:SharpenEdgeMasking=\"68\" crs:LuminanceSmoothing=\"0\" crs:AutoLateralCA=\"1\" crs:ToneCurveName2012=\"Custom\" crs:Version=\"16.0\" crs:ProcessVersion=\"15.4\" crs:HasSettings=\"True\" crs:AlreadyApplied=\"False\">\n      <crs:ToneCurvePV2012>\n        <rdf:Seq>\n          <rdf:li>0, 2</rdf:li>\n          <rdf:li>48, 45</rdf:li>\n          <rdf:li>118, 119</rdf:li>\n          <rdf:li>195, 196</rdf:li>\n          <rdf:li>255, 252</rdf:li>\n        </rdf:Seq>\n      </crs:ToneCurvePV2012>\n      <crs:ToneCurvePV2012Red>\n        <rdf:Seq>\n          <rdf:li>0, 0</rdf:li>\n          <rdf:li>54, 53</rdf:li>\n          <rdf:li>193, 195</rdf:li>\n          <rdf:li>255, 255</rdf:li>\n        </rdf:Seq>\n      </crs:ToneCurvePV2012Red>\n      <crs:ToneCurvePV2012Green>\n        <rdf:Seq>\n          <rdf:li>0, 0</rdf:li>\n          <rdf:li>58, 59</rdf:li>\n          <rdf:li>192, 192</rdf:li>\n          <rdf:li>255, 255</rdf:li>\n        </rdf:Seq>\n      </crs:ToneCurvePV2012Green>\n      <crs:ToneCurvePV2012Blue>\n        <rdf:Seq>\n          <rdf:li>0, 2</rdf:li>\n          <rdf:li>52, 53</rdf:li>\n          <rdf:li>198, 196</rdf:li>\n          <rdf:li>255, 254</rdf:li>\n        </rdf:Seq>\n      </crs:ToneCurvePV2012Blue>\n    </rdf:Description>\n  </rdf:RDF>\n</x:xmpmeta>"
  },
  {
    "rating": 2,
    "time": "10:00:02",
    "reason": "人脸质量偏低",
    "style": "人像柔光",
    "xml": "<x:xmpmeta xmlns:x=\"adobe:ns:meta/\">\n  <rdf:RDF xmlns:rdf=\"http://www.w3.org/1999/02/22-rdf-syntax-ns#\">\n    <rdf:Description rdf:about=\"\" xmlns:xmp=\"http://ns.adobe.com/xap/1.0/\" xmp:Rating=\"5\" xmlns:crs=\"http://ns.adobe.com/camera-raw-settings/1.0/\" crs:WhiteBalance=\"As Shot\" crs:Exposure2012=\"0.05\" crs:Contrast2012=\"3\" crs:Highlights2012=\"-23\" crs:Shadows2012=\"12\" crs:Whites2012=\"2\" crs:Blacks2012=\"-7\" crs:Texture=\"-3\" crs:Clarity2012=\"-5\" crs:Dehaze=\"0\" crs:Vibrance=\"5\" crs:Saturation=\"-2\" crs:HueAdjustmentBlue=\"-3\" crs:SaturationAdjustmentBlue=\"-3\" crs:SaturationAdjustmentOrange=\"-4\" crs:LuminanceAdjustmentOrange=\"7\" crs:HueAdjustmentGreen=\"3\" crs:SaturationAdjustmentGreen=\"-5\" crs:LuminanceAdjustmentBlue=\"-2\" crs:SplitToningShadowHue=\"218\" crs:SplitToningShadowSaturation=\"6\" crs:SplitToningHighlightHue=\"38\" crs:SplitToningHighlightSaturation=\"6\" crs:SplitToningBalance=\"8\" crs:ColorGradeBlending=\"58\" crs:ColorGradeMidtoneHue=\"35\" crs:ColorGradeMidtoneSat=\"2\" crs:Sharpness=\"32\" crs:SharpenEdgeMasking=\"68\" crs:LuminanceSmoothing=\"0\" crs:AutoLateralCA=\"1\" crs:ToneCurveName2012=\"Custom\" crs:Version=\"16.0\" crs:ProcessVersion=\"15.4\" crs:HasSettings=\"True\" crs:AlreadyApplied=\"False\">\n      <crs:ToneCurvePV2012>\n        <rdf:Seq>\n          <rdf:li>0, 2</rdf:li>\n          <rdf:li>48, 45</rdf:li>\n          <rdf:li>118, 119</rdf:li>\n          <rdf:li>195, 196</rdf:li>\n          <rdf:li>255, 252</rdf:li>\n        </rdf:Seq>\n      </crs:ToneCurvePV2012>\n      <crs:ToneCurvePV2012Red>\n        <rdf:Seq>\n          <rdf:li>0, 0</rdf:li>\n          <rdf:li>54, 53</rdf:li>\n          <rdf:li>193, 195</rdf:li>\n          <rdf:li>255, 255</rdf:li>\n        </rdf:Seq>\n      </crs:ToneCurvePV2012Red>\n      <crs:ToneCurvePV2012Green>\n        <rdf:Seq>\n          <rdf:li>0, 0</rdf:li>\n          <rdf:li>58, 59</rdf:li>\n          <rdf:li>192, 192</rdf:li>\n          <rdf:li>255, 255</rdf:li>\n        </rdf:Seq>\n      </crs:ToneCurvePV2012Green>\n      <crs:ToneCurvePV2012Blue>\n        <rdf:Seq>\n          <rdf:li>0, 2</rdf:li>\n          <rdf:li>52, 53</rdf:li>\n          <rdf:li>198, 196</rdf:li>\n          <rdf:li>255, 254</rdf:li>\n        </rdf:Seq>\n      </crs:ToneCurvePV2012Blue>\n    </rdf:Description>\n  </rdf:RDF>\n</x:xmpmeta>"
  }
];
const sampleRounds = [
  {
    "round": "1",
    "primary_rc_1": "0",
    "primary_http_1": "200",
    "primary_http_2": "204",
    "active": "primary",
    "download_route": "primary",
    "http": "200",
    "bytes": "500000",
    "seconds": "1.737"
  },
  {
    "round": "2",
    "primary_rc_1": "0",
    "primary_http_1": "200",
    "primary_http_2": "204",
    "active": "primary",
    "download_route": "primary",
    "http": "200",
    "bytes": "500000",
    "seconds": "1.843"
  },
  {
    "round": "3",
    "primary_rc_1": "28",
    "primary_http_1": "0",
    "primary_http_2": "0",
    "active": "primary",
    "download_route": "backup",
    "http": "200",
    "bytes": "500000",
    "seconds": "1.723"
  },
  {
    "round": "4",
    "primary_rc_1": "28",
    "primary_http_1": "0",
    "primary_http_2": "0",
    "active": "primary",
    "download_route": "backup",
    "http": "200",
    "bytes": "500000",
    "seconds": "1.058"
  },
  {
    "round": "5",
    "primary_rc_1": "28",
    "primary_http_1": "0",
    "primary_http_2": "0",
    "active": "backup",
    "download_route": "backup",
    "http": "200",
    "bytes": "500000",
    "seconds": "1.731"
  },
  {
    "round": "6",
    "primary_rc_1": "28",
    "primary_http_1": "0",
    "primary_http_2": "0",
    "active": "backup",
    "download_route": "backup",
    "http": "200",
    "bytes": "500000",
    "seconds": "1.331"
  },
  {
    "round": "7",
    "primary_rc_1": "0",
    "primary_http_1": "200",
    "primary_http_2": "204",
    "active": "backup",
    "download_route": "backup",
    "http": "200",
    "bytes": "500000",
    "seconds": "1.112"
  },
  {
    "round": "8",
    "primary_rc_1": "0",
    "primary_http_1": "200",
    "primary_http_2": "204",
    "active": "backup",
    "download_route": "backup",
    "http": "200",
    "bytes": "500000",
    "seconds": "1.622"
  },
  {
    "round": "9",
    "primary_rc_1": "0",
    "primary_http_1": "200",
    "primary_http_2": "204",
    "active": "primary",
    "download_route": "primary",
    "http": "200",
    "bytes": "500000",
    "seconds": "1.892"
  },
  {
    "round": "10",
    "primary_rc_1": "0",
    "primary_http_1": "200",
    "primary_http_2": "204",
    "active": "primary",
    "download_route": "primary",
    "http": "200",
    "bytes": "500000",
    "seconds": "1.805"
  }
];
