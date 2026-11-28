import Foundation

/// 大师重拍：手机随手拍的一段视频，让一位大导演 / 摄影师用专业电影机重拍会是什么样。
/// 只改摄影（光线、色彩、镜头、景深、稳定感、构图的讲究），人、动作、场景都不变。
enum ShotDirector: String, CaseIterable, Identifiable {
    case wongKarWai, cameron, nolan, villeneuve, deakins, lubezki, wesAnderson, kubrick, fincher,
         spielberg, ridleyScott, michaelMann, zhangYimou, iwai, koreeda, hou, sofiaCoppola

    var id: String { rawValue }

    var title: String {
        switch self {
        case .wongKarWai: return "王家卫"
        case .cameron: return "卡梅隆"
        case .nolan: return "诺兰"
        case .villeneuve: return "维伦纽瓦"
        case .deakins: return "罗杰·迪金斯"
        case .lubezki: return "卢贝兹基"
        case .wesAnderson: return "韦斯·安德森"
        case .kubrick: return "库布里克"
        case .fincher: return "芬奇"
        case .spielberg: return "斯皮尔伯格"
        case .ridleyScott: return "雷德利·斯科特"
        case .michaelMann: return "迈克尔·曼"
        case .zhangYimou: return "张艺谋"
        case .iwai: return "岩井俊二"
        case .koreeda: return "是枝裕和"
        case .hou: return "侯孝贤"
        case .sofiaCoppola: return "索菲亚·科波拉"
        }
    }

    /// 这位的拍法（英文给模型看）：光线、色彩、镜头、运动、常用的机器。
    var style: String {
        switch self {
        case .wongKarWai:
            return "Wong Kar-wai with cinematographer Christopher Doyle: moody, intimate and dreamlike; saturated neon greens, reds and amber against deep shadows; step-printed slow-shutter motion smear on movement; close, slightly wide-angle handheld framing that feels voyeuristic; smoky, humid night atmosphere; shot on 35mm film"
        case .cameron:
            return "James Cameron: epic, crystal-clear large-format spectacle; cool blue-teal shadows with warm glowing highlights; very high dynamic range and pristine detail; sweeping, perfectly smooth crane and Technocrane moves; shot on ARRI Alexa 65 with large-format lenses"
        case .nolan:
            return "Christopher Nolan with Hoyte van Hoytema: grounded, monumental realism; natural and practical light only; muted cool palette with rich deep blacks; immense scale and crisp IMAX clarity; steady, purposeful camera; shot on IMAX 65mm film"
        case .villeneuve:
            return "Denis Villeneuve: minimalist, monumental compositions with lots of negative space; hazy atmospheric light, silhouettes and soft volumetric beams; desaturated earthy palette; slow, deliberate, perfectly stabilized movement; shot on ARRI Alexa large format"
        case .deakins:
            return "cinematographer Roger Deakins: naturalistic, sculpted single-source lighting; soft contrast with beautiful silhouettes and window light; clean, precise composition; subtle restrained color; smooth dolly moves; shot on ARRI Alexa"
        case .lubezki:
            return "cinematographer Emmanuel Lubezki: immersive long fluid Steadicam movement; only natural light, golden hour and soft overcast; ultra-wide lenses close to the subject with deep focus; luminous, organic color; shot on ARRI Alexa 65"
        case .wesAnderson:
            return "Wes Anderson: perfectly symmetrical, centered, planimetric framing; pastel candy color palette; flat, even, storybook lighting; precise static shots and smooth lateral tracking; whimsical and tidy; shot on 35mm film"
        case .kubrick:
            return "Stanley Kubrick: one-point-perspective symmetry; cold, clinical and controlled; smooth gliding Steadicam; wide-angle lenses with deep focus; motivated practical light; shot on 35mm film"
        case .fincher:
            return "David Fincher: precise, locked-off or perfectly smooth motorized moves; low-key lighting with a desaturated green-yellow and steel-blue palette; razor-crisp digital clarity; meticulous, controlled framing; shot on RED digital cinema camera"
        case .spielberg:
            return "Steven Spielberg with Janusz Kamiński: warm, glowing backlight and god rays through haze; blooming highlights and gentle lens flares; dynamic, emotional camera moves with push-ins; rich nostalgic color; shot on 35mm film"
        case .ridleyScott:
            return "Ridley Scott: smoky, atmospheric shafts of light through haze; rich contrast and textured shadows; epic, painterly compositions; multi-camera coverage with grand moves; shot on ARRI Alexa"
        case .michaelMann:
            return "Michael Mann: digital night-city cinematography; sodium-vapor orange and electric cool blue; handheld urgency mixed with sleek tracking; shallow depth of field on faces against glittering city lights; shot on Sony Venice digital"
        case .zhangYimou:
            return "Zhang Yimou: bold, saturated blocks of color like red, gold and deep blue; grand symmetrical compositions; poetic, painterly lighting; graceful slow movement; shot on 35mm film"
        case .iwai:
            return "Shunji Iwai: soft, airy, slightly overexposed light; pastel, delicate colors and gentle lens flare; intimate floating handheld camera; tender, youthful, dreamy mood"
        case .koreeda:
            return "Hirokazu Kore-eda: quiet, observational everyday realism; soft natural daylight and warm interiors; static or gently moving camera at eye level; gentle, honest color; shot on 35mm film"
        case .hou:
            return "Hou Hsiao-hsien with Mark Lee Ping-bing: long, contemplative static takes; soft natural light, lamps and window light; muted warm palette with deep shadows; framed through doorways and foreground layers; shot on 35mm film"
        case .sofiaCoppola:
            return "Sofia Coppola: dreamy, soft natural light; muted pastel palette with blush pinks; quiet, lingering handheld and static shots; gentle, melancholy, intimate mood; shot on 35mm film"
        }
    }
}

/// 想指定的电影机（不指定就用这位导演常用的）。
enum CinemaCamera: String, CaseIterable, Identifiable {
    case auto, imax, alexa65, alexa35, film35, red, venice, anamorphic

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: return "导演常用的"
        case .imax: return "IMAX 胶片"
        case .alexa65: return "ARRI Alexa 65"
        case .alexa35: return "ARRI Alexa 35"
        case .film35: return "35mm 胶片"
        case .red: return "RED V-Raptor"
        case .venice: return "Sony Venice 2"
        case .anamorphic: return "变形宽银幕镜头"
        }
    }

    var english: String? {
        switch self {
        case .auto: return nil
        case .imax: return "IMAX 65mm film camera: enormous resolution, depth and clarity"
        case .alexa65: return "ARRI Alexa 65 large-format digital cinema camera with Prime 65 lenses: creamy skin tones, huge dynamic range"
        case .alexa35: return "ARRI Alexa 35 digital cinema camera with Cooke lenses: rich natural color, soft highlight roll-off"
        case .film35: return "35mm motion picture film (Kodak Vision3): organic color, gentle halation on highlights"
        case .red: return "RED V-Raptor 8K: ultra-crisp detail and punchy, clean color"
        case .venice: return "Sony Venice 2: clean, rich color and excellent low-light performance"
        case .anamorphic: return "anamorphic cinema lenses: oval bokeh, horizontal lens flares, cinematic widescreen feel"
        }
    }
}

enum MasterShot {
    static func prompt(_ director: ShotDirector, camera: CinemaCamera, extra: String) -> String {
        var text = "Re-shoot this phone video as if it were filmed by \(director.style)."
        if let cam = camera.english { text += " Use a \(cam)." }
        text += " Keep exactly the same people (faces, hair, body and clothing), the same actions and their timing, and the same place; do not add or remove people or objects."
        text += " Change only the cinematography: lighting, color grade, lens character and depth of field, stabilized and intentional camera feel, and refined composition. Remove the phone-video look (over-sharpening, HDR, digital noise and jitter)."
        text += " Cinematic and realistic, no added film grain, no text, captions, watermarks or logos."
        let more = extra.trimmingCharacters(in: .whitespacesAndNewlines)
        if !more.isEmpty { text += "\n" + more }
        return text
    }

    /// 只有照片：把这张照片拍成这位导演的一个镜头。
    static func photoPrompt(_ director: ShotDirector, camera: CinemaCamera, extra: String) -> String {
        var text = "Turn this photo into a short cinematic shot, as if it were filmed by \(director.style)."
        if let cam = camera.english { text += " Use a \(cam)." }
        text += " Keep exactly the same people (faces, hair, body and clothing), their pose and the same place; only add the natural, subtle motion and the camera move this director would use."
        text += " Professional cinematography: lighting, color grade, lens character and depth of field in this director's style."
        text += " Cinematic and realistic, no added film grain, no text, captions, watermarks or logos."
        let more = extra.trimmingCharacters(in: .whitespacesAndNewlines)
        if !more.isEmpty { text += "\n" + more }
        return text
    }
}
