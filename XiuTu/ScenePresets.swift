import Foundation

/// 按题材优化：选这张照片拍的是什么，AI 按这类照片的专业后期标准调光影和颜色。
/// 默认只取光影色彩（细节、脸、纹理都是原图），不改画面内容。
enum SceneKind: String, CaseIterable, Identifiable {
    case food, woman, man, kid, pet, landscape, city, architecture, street, event, studio

    var id: String { rawValue }

    var title: String {
        switch self {
        case .food: return "美食"
        case .woman: return "女生"
        case .man: return "男生"
        case .kid: return "儿童"
        case .pet: return "宠物"
        case .landscape: return "风景"
        case .city: return "城市"
        case .architecture: return "建筑"
        case .street: return "人文扫街"
        case .event: return "活动"
        case .studio: return "影棚商业"
        }
    }

    var symbol: String {
        switch self {
        case .food: return "fork.knife"
        case .woman: return "figure.stand.dress"
        case .man: return "figure.stand"
        case .kid: return "figure.and.child.holdinghands"
        case .pet: return "pawprint"
        case .landscape: return "mountain.2"
        case .city: return "building.2"
        case .architecture: return "building.columns"
        case .street: return "figure.walk"
        case .event: return "party.popper"
        case .studio: return "camera.aperture"
        }
    }

    /// 这一类照片的说法和后期师的身份。
    private var subject: (what: String, who: String) {
        switch self {
        case .food: return ("美食", "美食摄影师")
        case .woman: return ("女生人像", "人像摄影师")
        case .man: return ("男生人像", "人像摄影师")
        case .kid: return ("儿童", "儿童摄影师")
        case .pet: return ("宠物", "宠物摄影师")
        case .landscape: return ("风光", "风光摄影师")
        case .city: return ("城市", "城市风光摄影师")
        case .architecture: return ("建筑", "建筑摄影师")
        case .street: return ("人文纪实", "纪实摄影师")
        case .event: return ("活动", "活动摄影师")
        case .studio: return ("商业", "商业摄影师")
        }
    }

    /// 每一项：按钮名、图标、这一类照片的后期标准。
    private var items: [(String, String, String)] {
        switch self {
        case .food:
            return [
                ("中餐", "flame", "暖调，突出菜品的油亮光泽和锅气，酱色、红椒、青菜的颜色饱满诱人但不艳俗，背景略压暗让菜更突出"),
                ("日料", "fish", "清透干净的自然光，略偏冷白，生鱼片透亮的光泽和米饭的洁白，色彩淡雅克制，器皿和木质的质感清楚"),
                ("韩餐", "flame", "明亮温暖，泡菜和辣酱的红色鲜亮，烤肉焦香有光泽，小菜颜色丰富干净"),
                ("意大利菜", "leaf", "温暖的地中海阳光感，番茄红、罗勒绿、芝士和奶油色饱满，橄榄油光泽，阴影柔和"),
                ("法餐", "wineglass", "精致高级的米其林摆盘摄影风格，柔和侧光，色彩优雅克制，酱汁有光泽，背景干净略暗"),
                ("西式简餐", "sun.max", "明亮通透的自然光，清新干净，白盘和桌布洁白不发灰，食材颜色新鲜"),
                ("烧烤", "flame", "夜晚的暖色烟火气，炭火橙红的光，肉的焦边和油脂光泽明显，暗部干净"),
                ("火锅", "drop", "红油锅底鲜亮浓郁，热气腾腾的氛围，食材颜色新鲜，暖调热闹"),
                ("甜品", "birthday.cake", "明亮柔和的高调，奶油、粉色和水果的颜色清新可爱，质感细腻，光线柔和"),
                ("咖啡", "cup.and.saucer", "温暖的咖啡棕色调，拉花和奶泡细节清楚，木质和自然光的温度，有咖啡馆氛围"),
                ("饮品", "takeoutbag.and.cup.and.straw", "清爽明亮，饮料颜色鲜亮通透有透光感，冰块和水珠晶莹"),
                ("烘焙", "basket", "暖金色调，面包表皮焦脆的金黄和层次感，柔和的窗光"),
                ("街头小吃", "storefront", "生动的市井烟火气，暖色灯光，颜色鲜活有生活感"),
                ("家常菜", "house", "自然真实的暖调，干净明亮，颜色诱人但不过度"),
            ]
        case .woman:
            return [
                ("学生", "graduationcap", "清新干净的青春感，明亮通透，肤色白皙透亮带一点自然的粉，低反差的柔和光"),
                ("二十多岁", "sparkles", "明亮时尚，肤色通透有光泽，颜色清爽有活力"),
                ("轻熟", "sparkle", "质感高级，肤色自然均匀，光影层次柔和，颜色克制有氛围"),
                ("知性", "book", "优雅从容，暖中性色调，柔和的光线，画面干净，质感细腻"),
                ("优雅熟龄", "leaf", "温润有气色，柔和均匀的光线，颜色温暖端庄"),
                ("甜美", "heart", "粉嫩明亮，暖粉色调，柔光奶油感"),
                ("元气", "sun.max", "明亮的阳光感，颜色鲜明跳跃，活泼明快"),
                ("清冷", "snowflake", "冷白低饱和，干净通透，淡淡的蓝灰调，疏离的高级感"),
                ("温柔", "cloud", "柔和暖光，低反差，奶白和米色调，温婉朦胧"),
                ("酷飒", "bolt", "高反差，冷峻色调，硬朗的光影，杂志街拍质感"),
                ("文艺", "camera.filters", "胶片感，偏青绿或暖黄，低饱和，自然光，安静有故事感"),
                ("港风", "film", "港风电影色调，暖红和墨绿的对比，浓郁怀旧"),
            ]
        case .man:
            return [
                ("学生", "graduationcap", "清爽干净的阳光感，肤色自然健康，明亮通透"),
                ("青年", "figure.walk", "明快有型，干净利落，肤色健康"),
                ("商务", "briefcase", "沉稳专业，中性偏冷的色调，清晰利落，肤色健康"),
                ("成熟", "person.crop.square", "沉稳有质感，暖棕色调，脸部光影立体"),
                ("运动", "figure.run", "高反差有活力，颜色鲜明，肌理清楚"),
                ("潮流", "bolt", "杂志感的高反差，冷暖撞色，酷感"),
                ("文艺", "camera.filters", "低饱和的胶片感，自然光，安静"),
                ("硬汉", "mountain.2", "高反差，偏冷硬朗的光影，粗粝的质感"),
            ]
        case .kid:
            return [
                ("宝宝", "heart", "柔和明亮，肤色粉嫩透亮，奶白暖调"),
                ("儿童日常", "sun.max", "明亮活泼，颜色鲜艳干净"),
                ("亲子", "figure.and.child.holdinghands", "温馨的暖调，自然光，柔和亲切"),
            ]
        case .pet:
            return [
                ("猫咪", "cat", "毛发细节清楚有光泽，眼睛透亮有神，温暖自然的颜色"),
                ("狗狗", "dog", "毛发蓬松有光泽，眼睛有神，明亮温暖有活力"),
                ("其他萌宠", "pawprint", "毛发或皮肤质感清楚，眼睛有神，颜色自然"),
            ]
        case .landscape:
            return [
                ("山川", "mountain.2", "层次分明，空气通透，天空蓝而不假，山体立体有光影"),
                ("河流湖泊", "water.waves", "水面清澈通透，倒影清楚，颜色清新"),
                ("海边", "beach.umbrella", "清透的海蓝和沙滩，阳光明媚，天空干净"),
                ("大海", "water.waves", "海水深邃通透的蓝绿层次，浪花洁白有细节，海天交界清楚"),
                ("天空云彩", "cloud.sun", "天空湛蓝通透不假，云层立体有层次，高光不过曝"),
                ("山间小路", "figure.hiking", "幽静的山野氛围，林间透下柔和的光，绿色和泥土色自然有层次"),
                ("山谷", "mountain.2", "空气透视的层次感，远山淡、近景实，晨雾或阳光通透"),
                ("瀑布溪流", "drop", "水流洁白有质感，石头湿润的光泽，绿色清新"),
                ("沙漠", "sun.dust", "金黄暖调，沙丘光影起伏的立体感，天空干净"),
                ("公园", "tree", "明亮清新的自然光，绿色鲜活，轻松惬意"),
                ("森林", "tree", "绿色层次丰富自然不荧光，林间透光"),
                ("花海草原", "camera.macro", "颜色明媚饱满，花朵鲜艳但自然"),
                ("秋色", "leaf", "红叶黄叶的颜色浓郁温暖，层次丰富"),
                ("雪景", "snowflake", "雪洁白干净不发灰不偏色，冷蓝调通透"),
                ("日出日落", "sunset", "金色暖光，天空渐变丰富，剪影清楚，高光不过曝"),
                ("夜景", "moon.stars", "夜空深邃干净，灯光璀璨不溢出，暗部干净"),
                ("星空", "sparkles", "银河和星星清楚，夜空通透深蓝，地景有层次"),
                ("田园乡村", "house", "温暖自然的田园色彩，阳光柔和"),
            ]
        case .city:
            return [
                ("城市街景", "building.2", "干净通透，色彩鲜明有都市感，建筑线条清楚"),
                ("城市天际线", "building.2", "通透的蓝调，城市灯光和天空层次分明"),
                ("城市夜景", "moon.stars", "璀璨的灯光不溢出，夜空深蓝干净，冷暖对比漂亮"),
                ("霓虹灯", "lightbulb", "赛博霓虹的品红和青蓝，光晕漂亮，暗部干净"),
                ("小巷", "signpost.right", "安静有生活气息，光影斑驳，色彩温暖怀旧"),
                ("车站地铁", "tram", "现代都市的冷色调，线条利落，灯光干净"),
                ("咖啡街角", "cup.and.saucer", "温暖惬意的街角氛围，阳光柔和，色彩清新"),
            ]
        case .architecture:
            return [
                ("古建筑", "building.columns", "厚重的历史感，木构和砖瓦的质感，朱红、暖棕和金色沉稳古朴"),
                ("寺庙", "building.columns", "庄严宁静，暖色调，光影肃穆"),
                ("欧式老建筑", "building", "石材质感，温暖的古典色调，像油画一样厚重"),
                ("现代建筑", "building.2", "干净利落，偏冷的色调，线条清楚，极简高级"),
                ("室内空间", "sofa", "明亮通透，白墙不发灰，色温准确，家居杂志感"),
            ]
        case .street:
            return [
                ("扫街", "figure.walk", "街头纪实的味道，突出光影和反差，颜色略克制，有故事感"),
                ("人文纪实", "person.2", "真实自然，颜色克制，影调厚重有力量"),
                ("市井生活", "storefront", "烟火气，暖色调，生活气息浓"),
                ("旅行", "airplane", "明亮通透，旅行杂志的感觉，颜色鲜明"),
                ("夜晚街头", "moon", "霓虹灯的冷暖对比，电影感，暗部干净"),
            ]
        case .event:
            return [
                ("婚礼", "heart", "浪漫唯美，干净明亮，肤色好看，白纱不过曝有层次"),
                ("生日派对", "birthday.cake", "欢乐温暖，颜色鲜艳"),
                ("演唱会", "music.mic", "舞台灯光颜色浓烈，暗部干净，人物清楚"),
                ("运动比赛", "sportscourt", "清楚有冲击力，颜色鲜明"),
                ("毕业典礼", "graduationcap", "青春明亮，颜色清新"),
                ("年会会议", "person.3", "干净专业，肤色自然，现场灯光的偏色校正好"),
                ("展会", "rectangle.3.group", "干净明亮，展品颜色准确"),
            ]
        case .studio:
            return [
                ("影棚人像", "person.crop.rectangle", "专业影棚布光的质感，背景干净均匀，肤色准确，光影层次丰富"),
                ("形象照", "person.text.rectangle", "干净专业，背景纯净，肤色健康，商务感"),
                ("产品白底", "shippingbox", "电商主图标准：背景纯白干净不发灰，产品颜色准确，边缘清楚"),
                ("产品场景", "cube", "质感高级，产品颜色准确，有氛围感"),
                ("服装", "tshirt", "面料颜色准确，质感和纹理清楚"),
                ("美妆护肤", "drop", "包装颜色准确，高光干净，精致通透"),
                ("珠宝首饰", "sparkles", "金属和宝石的光泽闪耀，背景干净"),
                ("数码产品", "iphone", "冷静的科技感，金属和屏幕干净利落"),
            ]
        }
    }

    var presets: [AIPreset] {
        let (what, who) = subject
        return items.map { title, symbol, standard in
            AIPreset(title: title, symbol: symbol,
                     prompt: "你是专业的\(who)兼后期调色师。这是一张\(what)照片（\(title)）。按这类照片的专业后期标准把它优化成最好的效果：\(standard)。" +
                        "只做后期调整：曝光、光影、白平衡、色彩、反差和通透感；不要增加、删除、移动或改变画面里的任何东西，人物长相、表情、身材、构图都不变，不要加颗粒。画面保持彩色，结果是一张真实的照片。",
                     toneOnly: true)
        }
    }

    static var all: [AIPreset] { allCases.flatMap(\.presets) }
}
