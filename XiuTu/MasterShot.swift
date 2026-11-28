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

    /// 给人看的一两句：这位的风格。
    var summary: String {
        switch self {
        case .wongKarWai: return "霓虹绿和暗红的夜色，慢快门拖出的残影，贴着人物的手持镜头，暧昧、迷离、带着孤独感。《花样年华》《重庆森林》。"
        case .cameron: return "大画幅电影机拍出的史诗感，蓝绿冷调配暖色高光，画面通透到每根头发都清楚，镜头运动又大又稳。《阿凡达》《泰坦尼克号》。"
        case .nolan: return "IMAX 胶片的宏大与真实，只用自然光和实景光，冷静克制的低饱和色调，黑位很深。《星际穿越》《奥本海默》。"
        case .villeneuve: return "极简而巨大的构图，大片留白，薄雾里的剪影和光束，沙土一样的低饱和色，镜头慢而稳。《沙丘》《银翼杀手 2049》。"
        case .deakins: return "传奇摄影师。一盏光就雕出层次，窗光、剪影用得最漂亮，构图干净精准，颜色克制。《1917》《银翼杀手 2049》。"
        case .lubezki: return "传奇摄影师。只用自然光和黄金时刻，超广角贴近人物，长镜头像呼吸一样流动。《荒野猎人》《鸟人》。"
        case .wesAnderson: return "绝对对称、居中的构图，马卡龙粉彩配色，平光像童话绘本，镜头规规矩矩地平移。《布达佩斯大饭店》。"
        case .kubrick: return "一点透视的严格对称，冷峻、精确、带点压迫感，斯坦尼康平滑滑行，广角深焦。《闪灵》《2001 太空漫游》。"
        case .fincher: return "镜头精准得像机器，低调光，偏黄绿和钢蓝的冷色，数字画面锐利干净，阴郁又克制。《七宗罪》《社交网络》。"
        case .spielberg: return "逆光和薄雾里的光束，高光微微泛开，镜头情绪饱满地推进，颜色温暖怀旧。《E.T.》《拯救大兵瑞恩》。"
        case .ridleyScott: return "烟雾中穿透的光柱，浓郁的反差和质感，构图像油画一样宏大。《角斗士》《银翼杀手》。"
        case .michaelMann: return "数码拍城市夜景的开创者，钠灯橙配电光蓝，手持的紧张感，人物脸部浅景深对着城市灯海。《盗火线》《借刀杀人》。"
        case .zhangYimou: return "大块饱和的红、金、蓝，对称宏大的构图，光线像诗、像画，镜头缓慢优雅。《英雄》《大红灯笼高高挂》。"
        case .iwai: return "柔和、微微过曝的空气感，粉彩淡色和轻柔的光晕，飘浮的手持镜头，青春、温柔、像梦。《情书》《四月物语》。"
        case .koreeda: return "安静地观察日常，柔和的自然光和温暖的室内，平视、少动的镜头，颜色温柔真实。《小偷家族》《海街日记》。"
        case .hou: return "长时间静止的镜头，台灯和窗光的自然光，暖而暗的色调，常隔着门框、前景一层层看进去。《悲情城市》《刺客聂隐娘》。"
        case .sofiaCoppola: return "梦一样柔和的自然光，淡粉、奶油色的低饱和调子，安静停留的镜头，温柔又带点忧伤。《迷失东京》《绝代艳后》。"
        }
    }

    /// 这位拍空镜（没有人）的习惯（英文给模型看）。
    var emptyStyle: String {
        switch self {
        case .wongKarWai: return "neon signs reflected in wet streets, ticking clocks, smoky narrow corridors, rain on windows, blurred passing lights"
        case .cameron: return "epic vistas, water and sky, sweeping aerial moves revealing enormous scale"
        case .nolan: return "vast grounded landscapes and architecture, practical light, quiet tension, IMAX scale"
        case .villeneuve: return "monumental landscapes and brutalist architecture swallowed by fog and haze, tiny scale against huge forms"
        case .deakins: return "silhouetted shapes against glowing skies, a single window of warm light in the dark, clean geometric frames"
        case .lubezki: return "nature in natural light: sun flaring through trees, wind in grass, slow floating moves close to textures"
        case .wesAnderson: return "perfectly symmetrical facades and interiors, pastel colors, flat frontal framing, tidy miniature-like composition"
        case .kubrick: return "one-point-perspective corridors and rooms, cold symmetry, slow gliding forward move"
        case .fincher: return "cold empty rooms and streets at night, precise locked-off frames, green-yellow tint, ominous stillness"
        case .spielberg: return "god rays through haze, glowing skies, a sense of wonder, gentle crane up"
        case .ridleyScott: return "smoke and haze with shafts of light, textured surfaces, painterly epic wide shots"
        case .michaelMann: return "city at night from above and at street level, sodium and cyan lights, glittering skylines, cool digital night"
        case .zhangYimou: return "bold fields of color, red lanterns, fabric moving in wind, grand symmetrical spaces"
        case .iwai: return "soft light through windows and curtains, snow or petals drifting, airy overexposed skies"
        case .koreeda: return "quiet everyday objects, sunlight through curtains, a kitchen or street at rest, warm stillness"
        case .hou: return "long static shots of lamps, doorways and rooms seen through layers, light changing slowly"
        case .sofiaCoppola: return "hotel windows over a city, pastel interiors, soft daylight, lingering melancholy stillness"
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
    /// asReference = 用参考类模型：原视频只当参考（能改成任意时长），要照着它重新拍一遍。
    static func prompt(_ director: ShotDirector, camera: CinemaCamera, extra: String, asReference: Bool = false) -> String {
        var text = asReference
            ? "Recreate the reference video as a new, longer or shorter cinematic shot with the same people, actions and place, as if it were filmed by \(director.style)."
            : "Re-shoot this phone video as if it were filmed by \(director.style)."
        if let cam = camera.english { text += " Use a \(cam)." }
        text += " Keep exactly the same people if there are any (faces, hair, body and clothing), the same actions and their timing, and the same place; do not add or remove people or objects. If there are no people, keep it an empty shot with no people."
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
        text += " Keep exactly the same people if there are any (faces, hair, body and clothing), their pose and the same place; do not add people to an empty scene. Only add the natural, subtle motion and the camera move this director would use."
        text += " Professional cinematography: lighting, color grade, lens character and depth of field in this director's style."
        text += " Cinematic and realistic, no added film grain, no text, captions, watermarks or logos."
        let more = extra.trimmingCharacters(in: .whitespacesAndNewlines)
        if !more.isEmpty { text += "\n" + more }
        return text
    }
}
