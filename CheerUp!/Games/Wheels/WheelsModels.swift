import SwiftUI

// MARK: - Wheel Outcome Category (Happy vs Chaos Wheel)

enum WheelOutcomeType: String, CaseIterable, Identifiable {
    case happy
    case chaos

    var id: String { rawValue }

    var badgeText: String {
        switch self {
        case .happy:  return LanguageManager.shared.tr("HAPPY", "HAPPY", "HAPPY")
        case .chaos:  return LanguageManager.shared.tr("CHAOS", "CHAOS", "CAOS")
        }
    }

    var accentColor: Color {
        switch self {
        case .happy:  return Color(hex: 0x22C55E)
        case .chaos:  return Color(hex: 0xDF2955)
        }
    }
}

// MARK: - Party Challenge Categories (8 Wild Categories)

enum WheelChallengeCategory: String, CaseIterable, Identifiable {
    case absolutelyUnhinged
    case socialChaos
    case embarrassingMoments
    case actItOut
    case brutalTruths
    case friendshipUnderPressure
    case pureChaos
    case dareOrConsequence

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .absolutelyUnhinged:
            return LanguageManager.shared.tr("ABSOLUTELY UNHINGED", "TOTALEMENT DÉJANTÉ", "TOTALMENTE LOCO")
        case .socialChaos:
            return LanguageManager.shared.tr("SOCIAL CHAOS", "CHAOS SOCIAL", "CAOS SOCIAL")
        case .embarrassingMoments:
            return LanguageManager.shared.tr("EMBARRASSING MOMENTS", "MOMENTS GÊNANTS", "MOMENTO INCÓMODO")
        case .actItOut:
            return LanguageManager.shared.tr("ACT IT OUT", "EN SCÈNE", "ACTÚALO")
        case .brutalTruths:
            return LanguageManager.shared.tr("BRUTAL TRUTHS", "VÉRITÉS BRUTALES", "VERDADES BRUTALES")
        case .friendshipUnderPressure:
            return LanguageManager.shared.tr("FRIENDSHIP PRESSURE", "AMITIÉ SOUS PRESSION", "AMISTAD A PRUEBA")
        case .pureChaos:
            return LanguageManager.shared.tr("PURE CHAOS", "PUR CHAOS", "CAOS PURO")
        case .dareOrConsequence:
            return LanguageManager.shared.tr("DARE OR CONSEQUENCE", "CAP OU SANCTION", "RETO O CASTIGO")
        }
    }

    var shortIcon: String {
        switch self {
        case .absolutelyUnhinged:      return "🤪"
        case .socialChaos:             return "⚡"
        case .embarrassingMoments:     return "😳"
        case .actItOut:                return "🎭"
        case .brutalTruths:            return "💣"
        case .friendshipUnderPressure: return "⚖️"
        case .pureChaos:               return "🌀"
        case .dareOrConsequence:       return "🎲"
        }
    }

    var badgeColor: Color {
        switch self {
        case .absolutelyUnhinged:      return Color(hex: 0xFF8838)
        case .socialChaos:             return Color(hex: 0x00D2FF)
        case .embarrassingMoments:     return Color(hex: 0xFF6B81)
        case .actItOut:                return Color(hex: 0xA855F7)
        case .brutalTruths:            return Color(hex: 0xFF4B5C)
        case .friendshipUnderPressure: return Color(hex: 0xFFC83D)
        case .pureChaos:               return Color(hex: 0xDF2955)
        case .dareOrConsequence:       return Color(hex: 0x2EDB8A)
        }
    }
}

// MARK: - Progressive Chaos Heat Level

enum WheelHeatLevel: Int, CaseIterable {
    case warmUp = 1
    case spicy = 2
    case wild = 3
    case unhinged = 4

    var title: String {
        switch self {
        case .warmUp:
            return LanguageManager.shared.tr("WARM UP", "ÉCHAUFFEMENT", "CALENTANDO")
        case .spicy:
            return LanguageManager.shared.tr("SPICY", "ÉPICÉ", "PICANTE")
        case .wild:
            return LanguageManager.shared.tr("WILD", "SAUVAGE", "SALVAJE")
        case .unhinged:
            return LanguageManager.shared.tr("UNHINGED", "DÉJANTÉ", "DESATADO")
        }
    }

    var accentColor: Color {
        switch self {
        case .warmUp:   return Color(hex: 0x2EDB8A)
        case .spicy:    return Color(hex: 0xFFC83D)
        case .wild:     return Color(hex: 0xFF8838)
        case .unhinged: return Color(hex: 0xFF4B5C)
        }
    }

    static func forSessionSpin(_ sessionSpin: Int) -> WheelHeatLevel {
        switch sessionSpin {
        case 0...2: return .warmUp
        case 3...5: return .spicy
        case 6...8: return .wild
        default:    return .unhinged
        }
    }
}

// MARK: - Wheel Outcome Item

struct WheelOutcome: Identifiable {
    let id = UUID()
    let type: WheelOutcomeType
    let category: WheelChallengeCategory
    let intensity: Int
    let isGroupChallenge: Bool
    let emoji: String
    let titleEn: String
    let titleFr: String
    let titleEs: String
    let textEn: String
    let textFr: String
    let textEs: String
    let consequenceEn: String?
    let consequenceFr: String?
    let consequenceEs: String?
    let mood: MascotMood
    let timerSeconds: Int?
    let weight: Int

    var title: String {
        switch LanguageManager.shared.currentLanguage {
        case .french:  return titleFr
        case .spanish: return titleEs
        case .english: return titleEn
        }
    }

    var text: String {
        switch LanguageManager.shared.currentLanguage {
        case .french:  return textFr
        case .spanish: return textEs
        case .english: return textEn
        }
    }

    var consequenceText: String? {
        switch LanguageManager.shared.currentLanguage {
        case .french:  return consequenceFr
        case .spanish: return consequenceEs
        case .english: return consequenceEn
        }
    }

    var hasConsequence: Bool {
        consequenceEn != nil
    }

    init(
        type: WheelOutcomeType,
        category: WheelChallengeCategory = .absolutelyUnhinged,
        intensity: Int = 2,
        isGroupChallenge: Bool = false,
        emoji: String,
        titleEn: String,
        titleFr: String,
        titleEs: String,
        textEn: String,
        textFr: String,
        textEs: String,
        consequenceEn: String? = nil,
        consequenceFr: String? = nil,
        consequenceEs: String? = nil,
        mood: MascotMood,
        timerSeconds: Int? = nil,
        weight: Int = 10
    ) {
        self.type = type
        self.category = category
        self.intensity = max(1, min(4, intensity))
        self.isGroupChallenge = isGroupChallenge
        self.emoji = emoji
        self.titleEn = titleEn
        self.titleFr = titleFr
        self.titleEs = titleEs
        self.textEn = textEn
        self.textFr = textFr
        self.textEs = textEs
        self.consequenceEn = consequenceEn
        self.consequenceFr = consequenceFr
        self.consequenceEs = consequenceEs
        self.mood = mood
        self.timerSeconds = timerSeconds
        self.weight = weight
    }
}

// MARK: - Wheel Segments Data

struct WheelSegment: Identifiable {
    let id: Int
    let color: Color
}

// MARK: - Wheels Data & Extreme Party Outcomes (144 Challenges Across 8 Categories)

struct WheelsData {
    static let segments: [WheelSegment] = [
        WheelSegment(id: 0,  color: Color(hex: 0xFF4B5C)),
        WheelSegment(id: 1,  color: Color(hex: 0xFF8838)),
        WheelSegment(id: 2,  color: Color(hex: 0x3D7BFF)),
        WheelSegment(id: 3,  color: Color(hex: 0xFFC83D)),
        WheelSegment(id: 4,  color: Color(hex: 0x2EDB8A)),
        WheelSegment(id: 5,  color: Color(hex: 0x8B5CF6)),
        WheelSegment(id: 6,  color: Color(hex: 0x028090)),
        WheelSegment(id: 7,  color: Color(hex: 0xFF6B81)),
        WheelSegment(id: 8,  color: Color(hex: 0x54A0FF)),
        WheelSegment(id: 9,  color: Color(hex: 0xFECA57)),
        WheelSegment(id: 10, color: Color(hex: 0x1DD1A1)),
        WheelSegment(id: 11, color: Color(hex: 0x5F27CD))
    ]

    static let outcomes: [WheelOutcome] =
        absolutelyUnhingedOutcomes
        + socialChaosOutcomes
        + embarrassingMomentsOutcomes
        + actItOutOutcomes
        + brutalTruthsOutcomes
        + friendshipUnderPressureOutcomes
        + pureChaosOutcomes
        + dareOrConsequenceOutcomes

    // MARK: 1. ABSOLUTELY UNHINGED (18 Challenges)
    private static let absolutelyUnhingedOutcomes: [WheelOutcome] = [
        WheelOutcome(
            type: .chaos, category: .absolutelyUnhinged, intensity: 2, emoji: "🤳",
            titleEn: "Fake Influencer Apology", titleFr: "Fausses Excuses d'Influenceur", titleEs: "Disculpa Falsa de Influencer",
            textEn: "Sigh deeply at an imaginary camera and deliver a 30 second tearful influencer apology for hogging all the good vibes tonight.",
            textFr: "Soupirez devant une caméra imaginaire et faites 30 secondes de fausses excuses en larmes pour avoir volé toute l'attention ce soir.",
            textEs: "Suspira frente a una cámara imaginaria y da 30 segundos de disculpas falsas llorando por robarte toda la atención esta noche.",
            mood: .dizzy, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .absolutelyUnhinged, intensity: 3, emoji: "👟",
            titleEn: "Luxury Shoe Auction", titleFr: "Enchères de Chaussure", titleEs: "Subasta de Zapato",
            textEn: "Take off one shoe, hold it like a museum diamond, and spend 30 seconds aggressively auctioning it to the room starting at $10,000.",
            textFr: "Enlevez une chaussure, tenez la comme un diamant et vendez la aux enchères pendant 30 secondes à partir de 10 000 euros.",
            textEs: "Quítate un zapato, sostenlo como un diamante y subástalo con intensidad durante 30 segundos empezando en $10,000.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .absolutelyUnhinged, intensity: 3, emoji: "🕵️",
            titleEn: "Crime Scene Chalk Outline", titleFr: "Scène de Crime au Sol", titleEs: "Escena del Crimen",
            textEn: "Lie dramatic and motionless on the floor for 30 seconds while the player to your right acts as a detective explaining your absurd demise.",
            textFr: "Allongez vous immobile au sol pendant 30 secondes pendant que votre voisin joue un détective expliquant votre chute absurde.",
            textEs: "Acuéstate inmóvil en el suelo por 30 segundos mientras tu vecino actúa como detective explicando tu final absurdo.",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .absolutelyUnhinged, intensity: 2, emoji: "🪑",
            titleEn: "Heartfelt Apology to a Chair", titleFr: "Excuses Dramatiques à la Chaise", titleEs: "Disculpa Dramática a la Silla",
            textEn: "Kneel beside the nearest chair and deliver a 30 second emotional speech apologizing for taking its support for granted.",
            textFr: "Agenouillez vous près d'une chaise et faites un discours ému de 30 secondes pour vous excuser de ne jamais la remercier.",
            textEs: "Arrodíllate junto a una silla y da un discurso emotivo de 30 segundos pidiéndole perdón por no valorar su apoyo.",
            mood: .dizzy, timerSeconds: 30
        ),
        WheelOutcome(
            type: .happy, category: .absolutelyUnhinged, intensity: 1, emoji: "🛸",
            titleEn: "Conspiracy TED Talk", titleFr: "Conférence Complotiste", titleEs: "Charla Conspirativa",
            textEn: "Stand up and give a dead serious 30 second presentation proving that squirrels are secretly running the global economy.",
            textFr: "Levez vous et faites un exposé ultra sérieux de 30 secondes prouvant que les écureuils dirigent l'économie mondiale.",
            textEs: "Ponte de pie y da una charla muy seria de 30 segundos demostrando que las ardillas controlan la economía mundial.",
            mood: .sus, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .absolutelyUnhinged, intensity: 3, emoji: "💍",
            titleEn: "Vegas Wedding Toast", titleFr: "Discours de Mariage Express", titleEs: "Brindis de Boda en Vegas",
            textEn: "Raise an imaginary glass and give a 30 second emotional best friend speech for two players here as if they secretly eloped an hour ago.",
            textFr: "Levez un verre imaginaire et improvisez 30 secondes de discours de témoin pour deux joueurs comme s'ils venaient de se marier en secret.",
            textEs: "Levanta una copa imaginaria y da un brindis emotivo de 30 segundos por dos jugadores como si acabaran de casarse en secreto.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .absolutelyUnhinged, intensity: 4, emoji: "📞",
            titleEn: "Emergency Soup Hotline", titleFr: "Urgence Recette de Soupe", titleEs: "Emergencia de Sopa",
            textEn: "Call a friend who is not here on speakerphone and spend 30 seconds urgently asking how to boil water without laughing once.",
            textFr: "Appelez un ami absent en haut parleur et demandez lui pendant 30 secondes comment faire bouillir de l'eau sans rire.",
            textEs: "Llama en altavoz a un amigo que no esté aquí y pregúntale urgente durante 30 segundos cómo hervir agua sin reírte.",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .absolutelyUnhinged, intensity: 3, emoji: "📺",
            titleEn: "Unhinged Infomercial", titleFr: "Télé Achat Délirant", titleEs: "Infomercial Desquiciado",
            textEn: "Grab the weirdest item in sight and scream pitch it for 30 seconds like a 3 AM infomercial host whose rent is due tonight.",
            textFr: "Attrapez l'objet le plus bizarre autour de vous et vendez le pendant 30 secondes comme un animateur de télé achat à 3h du matin.",
            textEs: "Toma el objeto más raro a la vista y véndelo a gritos durante 30 segundos como conductor de infomercial de madrugada.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .absolutelyUnhinged, intensity: 4, emoji: "🤖",
            titleEn: "Glitching AI Assistant", titleFr: "Assistant Vocal en Panne", titleEs: "Asistente Virtual Dañado",
            textEn: "Act as the group's malfunctioning smart speaker for 30 seconds, answering every question loudly and completely wrong.",
            textFr: "Jouez une enceinte connectée détraquée pendant 30 secondes en répondant tout haut et complètement à côté à chaque question.",
            textEs: "Actúa como un asistente virtual dañado durante 30 segundos respondiendo fuerte y totalmente mal a todo lo que te pregunten.",
            mood: .dizzy, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .absolutelyUnhinged, intensity: 4, isGroupChallenge: true, emoji: "🚨",
            titleEn: "Fake Paparazzi Swarm", titleFr: "Meute de Paparazzis", titleEs: "Enjambre de Paparazzis",
            textEn: "GROUP: For 30 seconds everyone swarms the spinner like frantic paparazzi shouting absurd celebrity questions while they try to walk past.",
            textFr: "GROUPE : Pendant 30 secondes tout le monde entoure le joueur comme des paparazzis hystériques en criant des questions absurdes.",
            textEs: "GRUPO: Durante 30 segundos todos rodean al jugador como paparazzis frenéticos gritando preguntas absurdas de celebridad.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .absolutelyUnhinged, intensity: 3, emoji: "🍽️",
            titleEn: "Michelin Air Sommelier", titleFr: "Sommelier d'Oxygène", titleEs: "Catador de Aire",
            textEn: "Swirl an empty cup, sniff it deeply, and give a pretentious 30 second luxury review of the room's air quality and vintage.",
            textFr: "Faites tourner un verre vide, humez le et livrez 30 secondes de critique gastronomique snob sur l'air de la pièce.",
            textEs: "Gira un vaso vacío, huélelo profundo y da 30 segundos de reseña gourmet arrogante sobre el aire de la sala.",
            mood: .sus, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .absolutelyUnhinged, intensity: 4, emoji: "🎙️",
            titleEn: "Presidential Campaign Ad", titleFr: "Spot Présidentiel Absurde", titleEs: "Campaña Presidencial",
            textEn: "Stand on your feet and deliver a booming 30 second campaign speech promising to outlaw Mondays and make naps mandatory.",
            textFr: "Debout, lancez un discours présidentiel passionné de 30 secondes promettant d'interdire le lundi et de rendre la sieste obligatoire.",
            textEs: "De pie, da un discurso presidencial intenso de 30 segundos prometiendo prohibir los lunes y hacer obligatoria la siesta.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .happy, category: .absolutelyUnhinged, intensity: 1, emoji: "🔮",
            titleEn: "Suspicious Palm Reader", titleFr: "Voyant Improvisé", titleEs: "Lector de Manos Dudoso",
            textEn: "Grab the hand of the player to your left and spend 30 seconds predicting wildly specific, ridiculous events in their week.",
            textFr: "Prenez la main de votre voisin de gauche et prédisez lui pendant 30 secondes des événements absurdement précis pour sa semaine.",
            textEs: "Toma la mano de tu vecino izquierdo y predice durante 30 segundos sucesos ridículamente específicos para su semana.",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .absolutelyUnhinged, intensity: 4, emoji: "🛸",
            titleEn: "Hostage Negotiation for Snacks", titleFr: "Négociation de Snacks", titleEs: "Negociación por Botanas",
            textEn: "Hold a pillow or snack bag dramatically and spend 30 seconds listing your outrageous demands before releasing it safely.",
            textFr: "Tenez un coussin ou un paquet de snacks et listez pendant 30 secondes vos exigences délirantes avant de le libérer.",
            textEs: "Sostén un cojín o bolsa de botanas y pasa 30 segundos exigiendo demandas absurdas antes de liberarlo sano y salvo.",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .absolutelyUnhinged, intensity: 3, emoji: "⛈️",
            titleEn: "Doomsday Weather Anchor", titleFr: "Météo Apocalyptique", titleEs: "Meteorólogo del Caos",
            textEn: "Point at a blank wall like a green screen for 30 seconds reporting a Category 5 storm of bad decisions hitting this exact room.",
            textFr: "Pointez un mur vide comme un fond vert pendant 30 secondes en annonçant une tempête de mauvaises décisions sur le salon.",
            textEs: "Señala una pared vacía como pantalla verde por 30 segundos anunciando una tormenta de malas decisiones en esta sala.",
            mood: .dizzy, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .absolutelyUnhinged, intensity: 4, isGroupChallenge: true, emoji: "🧟",
            titleEn: "Slow Motion Riot", titleFr: "Bagarre de Film au Ralenti", titleEs: "Pelea de Película Lenta",
            textEn: "GROUP: Everyone acts out an ultra dramatic slow motion action movie scene from 3 feet apart with zero physical contact for 30 seconds!",
            textFr: "GROUPE : Tout le monde joue une scène d'action au ralenti extrême à un mètre de distance sans aucun contact pendant 30 secondes !",
            textEs: "GRUPO: ¡Todos actúan una escena de acción en cámara lenta a un metro de distancia sin tocarse durante 30 segundos!",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .absolutelyUnhinged, intensity: 4, emoji: "🧾",
            titleEn: "Dramatic Lawyer Cross Exam", titleFr: "Interrogatoire d'Avocat", titleEs: "Interrogatorio de Juicio",
            textEn: "Pace the floor for 30 seconds grilling the player across from you about where they were when the last slice of pizza vanished.",
            textFr: "Arpentez la pièce pendant 30 secondes en cuisinant le joueur d'en face sur la disparition mystérieuse de la dernière part de pizza.",
            textEs: "Camina por la sala durante 30 segundos interrogando al jugador de enfrente sobre dónde estaba cuando desapareció la última pizza.",
            mood: .sus, timerSeconds: 30
        ),
        WheelOutcome(
            type: .happy, category: .absolutelyUnhinged, intensity: 2, emoji: "🏆",
            titleEn: "Lifetime Achievement Speech", titleFr: "César d'Honneur Imaginaire", titleEs: "Premio a la Trayectoria",
            textEn: "Hold a cup like a golden trophy and give a 30 second emotional speech thanking your haters for doubting your couch skills.",
            textFr: "Tenez un verre comme un trophée et faites 30 secondes de discours ému en remerciant vos jaloux d'avoir douté de vous.",
            textEs: "Sostén un vaso como trofeo de oro y da un discurso emotivo de 30 segundos agradeciendo a tus detractores.",
            mood: .party, timerSeconds: 30
        )
    ]

    // MARK: 2. SOCIAL CHAOS (18 Challenges)
    private static let socialChaosOutcomes: [WheelOutcome] = [
        WheelOutcome(
            type: .chaos, category: .socialChaos, intensity: 3, emoji: "📱",
            titleEn: "Camera Roll Roulette", titleFr: "Roulette Galerie Photo", titleEs: "Ruleta de Fotos",
            textEn: "Open your photo gallery, scroll blindly for 3 seconds, and explain the story behind whatever harmless photo your thumb lands on!",
            textFr: "Ouvrez vos photos, scrollez 3 secondes les yeux fermés et racontez l'histoire exacte du cliché sur lequel tombe votre pouce !",
            textEs: "¡Abre tu galería, desliza 3 segundos sin mirar y explica la historia exacta detrás de la foto donde caiga tu dedo!",
            mood: .wow
        ),
        WheelOutcome(
            type: .chaos, category: .socialChaos, intensity: 4, emoji: "💬",
            titleEn: "Mystery Text Wildcard", titleFr: "Message Mystère", titleEs: "Mensaje Misterioso",
            textEn: "Let the group compose a 5 word harmless, utterly confusing text to send to any friend in your contacts, then read the reply aloud!",
            textFr: "Laissez le groupe écrire un message innocent mais incompréhensible de 5 mots à un contact et lisez sa réponse à voix haute !",
            textEs: "¡Deja que el grupo redacte un mensaje inocente pero confuso de 5 palabras para un contacto y lee su respuesta en voz alta!",
            mood: .party
        ),
        WheelOutcome(
            type: .chaos, category: .socialChaos, intensity: 3, emoji: "🎭",
            titleEn: "Human Ventriloquist Puppet", titleFr: "Marionnette Humaine", titleEs: "Muñeco de Ventrílocuo",
            textEn: "Sit beside another player for 30 seconds: they move their mouth and arms silently while YOU speak their outrageous thoughts!",
            textFr: "Asseyez vous près d'un joueur pendant 30 secondes : il bouge les lèvres en silence pendant que VOUS doublez sa voix !",
            textEs: "Siéntate junto a otro jugador por 30 segundos: él mueve la boca en silencio mientras TÚ haces su voz con ideas locas.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .socialChaos, intensity: 2, emoji: "📣",
            titleEn: "Live Sports Commentary", titleFr: "Commentateur Survolté", titleEs: "Narrador de Final",
            textEn: "Narrate every tiny blink, posture shift, and breath of the person across from you for 30 seconds like a championship final!",
            textFr: "Commentez chaque geste et clignement d'yeux du joueur en face pendant 30 secondes comme une finale de championnat !",
            textEs: "¡Narra cada parpadeo y movimiento del jugador de enfrente durante 30 segundos como si fuera la final del mundial!",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .happy, category: .socialChaos, intensity: 1, emoji: "🥊",
            titleEn: "Main Event Ring Intro", titleFr: "Présentation de Boxe", titleEs: "Presentación de Boxeo",
            textEn: "Stand behind the player to your right and spend 30 seconds roaring an epic heavyweight ring introduction for them!",
            textFr: "Placez vous derrière votre voisin de droite et hurlez pendant 30 secondes sa présentation de champion poids lourd !",
            textEs: "¡Ponte detrás de tu vecino derecho y grita durante 30 segundos su presentación épica de campeón de peso pesado!",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .socialChaos, intensity: 3, emoji: "💇",
            titleEn: "Stylist Makeover", titleFr: "Relooking Express", titleEs: "Cambio de Look",
            textEn: "Give the group 30 seconds to style you using harmless hats, hoodies, glasses, or accessories nearby, and wear the look for 2 rounds!",
            textFr: "Le groupe a 30 secondes pour vous relooker avec lunettes, casquettes ou vestes autour de vous, à garder pendant 2 tours !",
            textEs: "¡El grupo tiene 30 segundos para estilizarte con gorras, lentes o prendas cercanas y debes llevarlo por 2 rondas!",
            mood: .dizzy, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .socialChaos, intensity: 3, emoji: "👁️",
            titleEn: "Soul Stare Showdown", titleFr: "Duel de Regard Extrême", titleEs: "Duelo de Miradas",
            textEn: "Lock eyes 12 inches apart with your biggest rival here for 30 seconds. First to laugh or blink must bow and call them Master!",
            textFr: "Fixez votre plus grand rival dans les yeux pendant 30 secondes. Le premier qui rit ou cligne s'incline et l'appelle Maître !",
            textEs: "Mira fijo a tu mayor rival durante 30 segundos. ¡El primero en reír o parpadear hace reverencia y lo llama Maestro!",
            mood: .sus, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .socialChaos, intensity: 4, isGroupChallenge: true, emoji: "⚡",
            titleEn: "30 Second Hot Seat", titleFr: "Chaise Brûlante", titleEs: "Silla Caliente",
            textEn: "GROUP: For 30 seconds everyone fires rapid questions at you at once, and you must answer every single one without hesitating!",
            textFr: "GROUPE : Pendant 30 secondes tout le monde vous bombarde de questions et vous devez répondre à tout sans hésiter !",
            textEs: "GRUPO: ¡Durante 30 segundos todos te lanzan preguntas rápidas y debes responder cada una sin dudar!",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .socialChaos, intensity: 3, emoji: "👑",
            titleEn: "Supreme Dictator of Posture", titleFr: "Dictateur des Postures", titleEs: "Dictador de Posturas",
            textEn: "Sculpt the player to your left into a ridiculous statue pose, and they must hold it for 30 full seconds while keeping a straight face!",
            textFr: "Placez votre voisin de gauche dans une pose de statue ridicule qu'il doit tenir 30 secondes sans sourire !",
            textEs: "Coloca a tu vecino izquierdo en una pose de estatua ridícula y debe mantenerla 30 segundos sin reírse.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .socialChaos, intensity: 2, emoji: "🪞",
            titleEn: "Shadow Clone", titleFr: "Clone Parfait", titleEs: "Clon Exacto",
            textEn: "Copy every single gesture, facial expression, and word tone of the player across from you in real time for 30 seconds.",
            textFr: "Copiez en direct chaque geste, mimique et intonation du joueur assis en face de vous pendant 30 secondes.",
            textEs: "Copia en tiempo real cada gesto, mueca y tono de voz del jugador frente a ti durante 30 segundos.",
            mood: .sus, timerSeconds: 30
        ),
        WheelOutcome(
            type: .happy, category: .socialChaos, intensity: 2, isGroupChallenge: true, emoji: "✌️",
            titleEn: "Room Wide RPS Tournament", titleFr: "Tournoi Général PFC", titleEs: "Torneo General PPT",
            textEn: "GROUP: Instant knockout Rock Paper Scissors tournament across the whole room! Everyone cheers the champion for 30 seconds!",
            textFr: "GROUPE : Tournoi éclair de Pierre Feuille Ciseaux dans toute la pièce ! Tout le monde acclame le vainqueur pendant 30 secondes !",
            textEs: "GRUPO: ¡Torneo relámpago de Piedra, Papel o Tijera entre todos! Aclamen al campeón durante 30 segundos.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .socialChaos, intensity: 4, emoji: "🕵️‍♂️",
            titleEn: "Phone Emoji Audit", titleFr: "Inspection d'Émojis", titleEs: "Auditoría de Emojis",
            textEn: "Open your keyboard's Recent Emojis tab, show it to the group, and spend 30 seconds defending why your top 5 emojis are there!",
            textFr: "Montrez vos émojis récents au groupe et défendez pendant 30 secondes la présence de vos 5 premiers émojis !",
            textEs: "¡Muestra tus emojis recientes al grupo y defiende durante 30 segundos por qué usaste esos primeros 5!",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .socialChaos, intensity: 3, emoji: "🤝",
            titleEn: "Impossible 7 Step Handshake", titleFr: "Check en 7 Étapes", titleEs: "Saludo de 7 Pasos",
            textEn: "You and the player to your left have 30 seconds to choreograph and perform an absurd 7 move championship handshake!",
            textFr: "Vous avez 30 secondes avec votre voisin de gauche pour inventer et réussir un check absurde en 7 mouvements !",
            textEs: "¡Tienes 30 segundos con tu vecino izquierdo para inventar y lograr un saludo absurdo de 7 pasos!",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .socialChaos, intensity: 4, emoji: "🎧",
            titleEn: "Silent Hype Squad", titleFr: "Supporters Muets", titleEs: "Porra Silenciosa",
            textEn: "Pick two players to tell a boring story for 30 seconds while you react behind them like it is the craziest plot twist in history!",
            textFr: "Deux joueurs racontent un truc banal pendant 30 secondes pendant que vous surréagissez derrière eux en silence !",
            textEs: "Dos jugadores cuentan algo aburrido por 30 segundos mientras tú reaccionas detrás como si fuera el mayor giro de la historia.",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .socialChaos, intensity: 3, emoji: "🫡",
            titleEn: "Overprotective Bodyguard", titleFr: "Garde du Corps Parano", titleEs: "Escolta Paranoico",
            textEn: "Hover beside the player to your right for 30 seconds, scanning the room for imaginary threats and whispering code words into your sleeve.",
            textFr: "Protégez votre voisin de droite pendant 30 secondes en scrutant les menaces imaginaires et en parlant dans votre manche.",
            textEs: "Escolta a tu vecino derecho por 30 segundos buscando amenazas imaginarias y hablando en clave a tu manga.",
            mood: .sus, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .socialChaos, intensity: 4, isGroupChallenge: true, emoji: "💣",
            titleEn: "Pass the Imaginary Bomb", titleFr: "Patate Chaude Explosive", titleEs: "Bomba Imaginaria",
            textEn: "GROUP: Toss an imaginary ticking bomb around the circle! You can only pass it after shouting a unique movie title before 30 seconds run out!",
            textFr: "GROUPE : Passez une bombe imaginaire en criant un titre de film unique chacun avant la fin des 30 secondes !",
            textEs: "GRUPO: ¡Pasen una bomba imaginaria gritando un título de película único antes de que acaben los 30 segundos!",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .happy, category: .socialChaos, intensity: 1, emoji: "👏",
            titleEn: "Uncomfortable Ovation", titleFr: "Ovation Interminable", titleEs: "Ovación Eterna",
            textEn: "GROUP: Everyone stands up and applauds the player to your left for 30 straight seconds while they awkwardly accept the honor!",
            textFr: "GROUPE : Tout le monde applaudit debout votre voisin de gauche pendant 30 secondes pendant qu'il salue gêné !",
            textEs: "GRUPO: ¡Todos aplauden de pie a tu vecino izquierdo durante 30 segundos seguidos mientras él agradece incómodo!",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .socialChaos, intensity: 4, emoji: "🎤",
            titleEn: "Red Carpet Roast Reporter", titleFr: "Journaliste Tapis Rouge", titleEs: "Reportero de Alfombra Roja",
            textEn: "Use a remote or bottle as a mic and interview three players in 30 seconds asking who styled their outfit tonight!",
            textFr: "Avec une bouteille en guise de micro, interviewez trois joueurs en 30 secondes sur le créateur de leur tenue !",
            textEs: "Usa una botella como micrófono y entrevista a tres jugadores en 30 segundos preguntando quién diseñó su ropa hoy.",
            mood: .party, timerSeconds: 30
        )
    ]

    // MARK: 3. EMBARRASSING MOMENTS (18 Challenges)
    private static let embarrassingMomentsOutcomes: [WheelOutcome] = [
        WheelOutcome(
            type: .chaos, category: .embarrassingMoments, intensity: 3, emoji: "🕺",
            titleEn: "Dead Silent Clubbing", titleFr: "Boîte de Nuit Sans Musique", titleEs: "Discoteca en Silencio Total",
            textEn: "Dance in the middle of the room with 100% festival headliner energy for 30 full seconds in total silence while everyone watches.",
            textFr: "Dansez au centre de la pièce à fond pendant 30 secondes dans un silence absolu sous le regard sérieux du groupe.",
            textEs: "Baila en el centro de la sala con máxima energía de festival durante 30 segundos en silencio total mientras todos miran.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .embarrassingMoments, intensity: 3, emoji: "🎵",
            titleEn: "Top Played Songs Expose", titleFr: "Top Musical Dévoilé", titleEs: "Exposición Musical",
            textEn: "Open your music app right now and read aloud your last 5 played songs with zero skipping or excuses!",
            textFr: "Ouvrez votre appli de musique maintenant et lisez à voix haute vos 5 derniers titres écoutés sans excuse !",
            textEs: "¡Abre tu app de música ahora mismo y lee en voz alta las últimas 5 canciones que escuchaste sin excusas!",
            mood: .wow
        ),
        WheelOutcome(
            type: .chaos, category: .embarrassingMoments, intensity: 3, emoji: "🎭",
            titleEn: "Opera Grocery List", titleFr: "Liste de Courses Lyrique", titleEs: "Lista del Súper en Ópera",
            textEn: "Stand up, clasp your hands dramatically, and sing a 30 second Italian style opera aria about buying toilet paper, eggs, and milk!",
            textFr: "Debout mains jointes, chantez pendant 30 secondes un grand air d'opéra sur l'achat du papier toilette, des œufs et du lait !",
            textEs: "De pie y con drama, canta durante 30 segundos un aria de ópera épica sobre comprar papel higiénico, huevos y leche.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .embarrassingMoments, intensity: 4, emoji: "😭",
            titleEn: "Oscar Worthy Fake Cry", titleFr: "Faux Sanglots d'Oscar", titleEs: "Llanto Falso de Óscar",
            textEn: "Spend 30 seconds delivering the most convincing, dramatic fake crying meltdown over running out of WiFi, then let the group rate it!",
            textFr: "Jouez pendant 30 secondes la crise de larmes la plus dramatique pour une panne de WiFi, puis laissez le groupe vous noter !",
            textEs: "Haz durante 30 segundos el llanto falso más dramático por quedarte sin WiFi y deja que el grupo te califique del 1 al 10.",
            mood: .dizzy, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .embarrassingMoments, intensity: 3, emoji: "🔍",
            titleEn: "Weirdest Search Confession", titleFr: "Recherche Google Avouée", titleEs: "Búsqueda Rara Confesada",
            textEn: "Open your browser search bar, read the weirdest harmless search sitting in your recent history, and defend yourself for 30 seconds!",
            textFr: "Ouvrez votre barre de recherche, lisez votre recherche récente la plus bizarre et défendez vous pendant 30 secondes !",
            textEs: "Abre tu historial de búsqueda reciente, lee lo más raro e inocente que buscaste y defiéndete durante 30 segundos.",
            mood: .sus, timerSeconds: 30
        ),
        WheelOutcome(
            type: .happy, category: .embarrassingMoments, intensity: 1, emoji: "📸",
            titleEn: "Extreme Fashion Runway", titleFr: "Défilé Extrême", titleEs: "Pasarela Extrema",
            textEn: "Strut back and forth across the room for 30 seconds serving outrageous high fashion faces while the group shouts photographer directions!",
            textFr: "Défilez dans la pièce pendant 30 secondes avec des moues haute couture exagérées sous les ordres photo du groupe !",
            textEs: "Desfila por la sala durante 30 segundos poniendo caras exageradas de alta costura mientras el grupo te dirige.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .embarrassingMoments, intensity: 4, emoji: "💌",
            titleEn: "Cheesy Love Poem to a Snack", titleFr: "Poème d'Amour à un Snack", titleEs: "Poema Cursi a una Botana",
            textEn: "Hold the nearest drink or snack, gaze into it romantically, and improvise a 30 second passionate poetry slam about it!",
            textFr: "Tenez la boisson ou le snack le plus proche et déclamez lui un poème romantique ultra passionné pendant 30 secondes !",
            textEs: "Toma la bebida o botana más cercana, mírala con romance e improvisa un poema apasionado de 30 segundos.",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .embarrassingMoments, intensity: 2, emoji: "🗿",
            titleEn: "Stone Face Torture", titleFr: "Torture Visage de Marbre", titleEs: "Tortura Cara de Piedra",
            textEn: "Sit deadpan in the center for 30 seconds while every player tries their hardest to make you smile without touching you!",
            textFr: "Restez de marbre pendant 30 secondes pendant que tout le monde tente de vous faire rire sans vous toucher !",
            textEs: "Quédate serio en el centro durante 30 segundos mientras todos intentan hacerte reír sin tocarte.",
            mood: .sus, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .embarrassingMoments, intensity: 4, emoji: "🎸",
            titleEn: "Stadium Rock Solo", titleFr: "Solo de Stade Déchaîné", titleEs: "Solo de Estadio",
            textEn: "Drop to your knees and perform a full 30 second stadium air guitar and vocal drum solo like 80,000 fans are screaming your name!",
            textFr: "À genoux, lâchez un solo d'air guitar et batterie vocale de 30 secondes comme devant un stade de 80 000 personnes !",
            textEs: "De rodillas, haz un solo de guitarra aérea y batería vocal de 30 segundos como frente a 80,000 fanáticos.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .embarrassingMoments, intensity: 3, emoji: "📝",
            titleEn: "Notes App Mystery", titleFr: "Mystère de l'Appli Notes", titleEs: "Misterio de Notas",
            textEn: "Open your phone's Notes app, read the title or random line of your strangest harmless note out loud, and refuse to give any context!",
            textFr: "Ouvrez votre appli Notes, lisez à voix haute une note bizarre et innocente sans donner le moindre contexte au groupe !",
            textEs: "¡Abre tu app de Notas, lee en voz alta una línea rara e inocente y niégate a dar cualquier contexto!",
            mood: .sus
        ),
        WheelOutcome(
            type: .chaos, category: .embarrassingMoments, intensity: 3, emoji: "🎤",
            titleEn: "Acapella Theme Song", titleFr: "Générique Acapella", titleEs: "Canción Tema Acapella",
            textEn: "Compose and sing your own dramatic 30 second superhero theme song starring yourself and your worst daily habit!",
            textFr: "Inventez et chantez pendant 30 secondes votre propre générique héroïque racontant votre pire habitude quotidienne !",
            textEs: "Inventa y canta durante 30 segundos tu propia canción de superhéroe sobre tu peor hábito diario.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .embarrassingMoments, intensity: 4, emoji: "🕺",
            titleEn: "Slow Motion Boyband Audition", titleFr: "Casting Boys Band", titleEs: "Audición de Boyband",
            textEn: "Grab an invisible mic stand, clutch your heart in the rain, and perform a 30 second 90s boyband heartbreak chorus!",
            textFr: "La main sur le cœur sous une pluie imaginaire, jouez pendant 30 secondes un refrain déchirant de boys band des années 90 !",
            textEs: "Con la mano en el corazón bajo lluvia imaginaria, actúa por 30 segundos un coro dramático de boyband noventera.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .embarrassingMoments, intensity: 2, emoji: "🧮",
            titleEn: "Calculator History Expose", titleFr: "Historique Calculatrice", titleEs: "Historial de Calculadora",
            textEn: "Open your phone calculator history (or recent alarms) and show the group the dumbest math you needed help with!",
            textFr: "Montrez l'historique de votre calculatrice (ou vos 12 réveils d'affilée) pour que le groupe juge vos calculs !",
            textEs: "¡Muestra el historial de tu calculadora (o tus 12 alarmas seguidas) para que el grupo juzgue tus cuentas!",
            mood: .dizzy
        ),
        WheelOutcome(
            type: .chaos, category: .embarrassingMoments, intensity: 3, emoji: "🎬",
            titleEn: "Dramatic Selfie Photoshoot", titleFr: "Séance Selfie Extrême", titleEs: "Sesión de Selfies Extrema",
            textEn: "Let the player to your left direct you through 30 seconds of ridiculous model poses while taking dramatic air snapshots!",
            textFr: "Laissez votre voisin de gauche vous diriger pendant 30 secondes dans des poses de star absurdes !",
            textEs: "Deja que tu vecino izquierdo te dirija durante 30 segundos haciendo poses ridículas de estrella.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .embarrassingMoments, intensity: 4, emoji: "🗣️",
            titleEn: "Movie Villain Laugh Off", titleFr: "Concours Rire Démoniaque", titleEs: "Competencia de Risa Malvada",
            textEn: "Spend 30 seconds escalating from a tiny giggle into the loudest, most unhinged cartoon supervillain laugh you can muster!",
            textFr: "Pendant 30 secondes, passez d'un petit gloussement au rire de super méchant le plus théâtral et déjanté possible !",
            textEs: "Durante 30 segundos pasa de una risita tímida a la carcajada de supervillano más exagerada y loca posible.",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .embarrassingMoments, intensity: 4, emoji: "🩰",
            titleEn: "Interpretive WiFi Tragedy", titleFr: "Ballet de la Batterie Faible", titleEs: "Ballet de Batería Baja",
            textEn: "Perform a 30 second contemporary ballet piece expressing the sheer agony of your phone dying at 1% battery!",
            textFr: "Interprétez 30 secondes de danse contemporaine exprimant le drame absolu d'un téléphone qui s'éteint à 1 % de batterie !",
            textEs: "Baila 30 segundos de danza contemporánea expresando la tragedia absoluta de quedarte con 1% de batería.",
            mood: .dizzy, timerSeconds: 30
        ),
        WheelOutcome(
            type: .happy, category: .embarrassingMoments, intensity: 2, emoji: "🎺",
            titleEn: "Human Trumpet Fanfare", titleFr: "Fanfare à la Bouche", titleEs: "Fanfarria Vocal",
            textEn: "Perform a 30 second royal brass fanfare using only your lips and hands whenever anyone makes eye contact with you!",
            textFr: "Jouez une fanfare royale de 30 secondes uniquement avec votre bouche en regardant chaque joueur dans les yeux !",
            textEs: "Interpreta una fanfarria real de 30 segundos solo con tu boca mirando a cada jugador a los ojos.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .embarrassingMoments, intensity: 4, emoji: "🏋️",
            titleEn: "Gym Bro Hype Coach", titleFr: "Coach Muscu Survolté", titleEs: "Entrenador Exagerado",
            textEn: "Flex aggressively and spend 30 seconds coaching an invisible client through lifting a single chip like it weighs 900 pounds!",
            textFr: "Contractez les muscles et coachez pendant 30 secondes un élève imaginaire soulevant une chips comme si elle pesait 400 kilos !",
            textEs: "Presume músculos y entrena a gritos por 30 segundos a un cliente invisible levantando una papita como si pesara 400 kilos.",
            mood: .wow, timerSeconds: 30
        )
    ]

    // MARK: 4. ACT IT OUT (18 Challenges)
    private static let actItOutOutcomes: [WheelOutcome] = [
        WheelOutcome(
            type: .chaos, category: .actItOut, intensity: 3, emoji: "😱",
            titleEn: "Telenovela Evil Twin Twist", titleFr: "Jumeau Maléfique Télénovela", titleEs: "Gemelo Malvado de Telenovela",
            textEn: "Point at a player and act out a 30 second Spanish soap opera meltdown accusing them of stealing your inheritance AND your identity!",
            textFr: "Pointez un joueur et jouez pendant 30 secondes une scène de télénovela l'accusant d'avoir volé votre héritage et votre identité !",
            textEs: "Señala a un jugador y actúa por 30 segundos una escena de telenovela acusándolo de robar tu herencia y tu identidad.",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .actItOut, intensity: 3, emoji: "👨‍🍳",
            titleEn: "Furious Celebrity Chef", titleFr: "Chef Étoilé en Furie", titleEs: "Chef Estrella Furioso",
            textEn: "Inspect the room like a furious TV chef for 30 seconds, roasting imaginary dishes and yelling that the air is undercooked!",
            textFr: "Inspectez la pièce pendant 30 secondes comme un chef télé furieux en criant que même l'ambiance manque d'assaisonnement !",
            textEs: "Inspecciona la sala durante 30 segundos como chef furioso de televisión gritando que hasta el aire está crudo.",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .actItOut, intensity: 4, isGroupChallenge: true, emoji: "💔",
            titleEn: "Dramatic Fries Breakup", titleFr: "Rupture pour une Frite", titleEs: "Ruptura por unas Papas",
            textEn: "GROUP DUO: Pick a co star! Improvise a 30 second heartbreaking movie breakup because one of you ate the last fry in the bag!",
            textFr: "DUO : Choisissez un partenaire et improvisez 30 secondes de rupture déchirante à cause de la dernière frite mangée en traître !",
            textEs: "DÚO: ¡Elige pareja e improvisen 30 segundos de ruptura desgarradora de película por haberse comido la última papa frita!",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .happy, category: .actItOut, intensity: 2, emoji: "🎬",
            titleEn: "Blockbuster Morning Trailer", titleFr: "Bande Annonce Hollywoodienne", titleEs: "Tráiler Épico de tu Mañana",
            textEn: "Use your deepest movie trailer voice for 30 seconds to turn waking up late this morning into a summer action thriller!",
            textFr: "Avec une voix grave de bande annonce, transformez pendant 30 secondes votre réveil de ce matin en film d'action explosif !",
            textEs: "Con voz profunda de tráiler de cine, convierte durante 30 segundos tu mañana de hoy en un thriller de acción.",
            mood: .happy, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .actItOut, intensity: 4, emoji: "🎭",
            titleEn: "Player Impersonation Roulette", titleFr: "Imitation d'un Joueur", titleEs: "Imitación Secreta",
            textEn: "Secretly pick someone in this room and exaggerate their mannerisms, catchphrases, and posture for 30 seconds until the group guesses who!",
            textFr: "Choisissez secrètement quelqu'un ici et exagérez ses tics et sa posture pendant 30 secondes jusqu'à ce que le groupe devine !",
            textEs: "Elige en secreto a alguien de la sala y exagera sus gestos y frases durante 30 segundos hasta que todos adivinen.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .actItOut, intensity: 3, emoji: "🏴‍☠️",
            titleEn: "Pirate Tech Support", titleFr: "Support Technique Pirate", titleEs: "Soporte Técnico Pirata",
            textEn: "Spend 30 seconds in a booming pirate accent trying to help an imaginary grandma reset her WiFi router on the seven seas!",
            textFr: "Pendant 30 secondes avec un gros accent pirate, aidez une grand mère imaginaire à redémarrer sa box internet !",
            textEs: "Durante 30 segundos y con acento pirata exagerado, ayuda a una abuelita imaginaria a reiniciar su módem WiFi.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .actItOut, intensity: 3, emoji: "👻",
            titleEn: "1800s Time Traveler", titleFr: "Voyageur du XIXe Siècle", titleEs: "Viajero del Siglo XIX",
            textEn: "Act like a shocked Victorian aristocrat from 1850 who just teleported into this room for 30 seconds and is terrified of LED lights and phones!",
            textFr: "Jouez pendant 30 secondes un aristocrate de 1850 téléporté ici et totalement terrifié par les écrans et l'électricité !",
            textEs: "Actúa durante 30 segundos como un aristócrata de 1850 recién teletransportado y aterrado por los celulares y las luces.",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .actItOut, intensity: 4, emoji: "🦹",
            titleEn: "Unhinged Supervillain Reveal", titleFr: "Monologue du Grand Méchant", titleEs: "Discurso del Supervillano",
            textEn: "Pace slowly with hands behind your back for 30 seconds unveiling your master plan to replace all coffee on Earth with decaf!",
            textFr: "Mains dans le dos pendant 30 secondes, dévoilez votre plan diabolique pour remplacer tout le café du monde par du décaféiné !",
            textEs: "Camina lento durante 30 segundos revelando tu plan malévolo para reemplazar todo el café del planeta por descafeinado.",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .actItOut, intensity: 2, emoji: "🐊",
            titleEn: "Attenborough Party Safari", titleFr: "Documentaire dans le Salon", titleEs: "Documental de la Fiesta",
            textEn: "Crouch behind furniture and whisper a 30 second wildlife documentary observing the strange mating and snacking rituals of your friends!",
            textFr: "Accroupi derrière un meuble, chuchotez pendant 30 secondes un documentaire animalier sur le comportement étrange de vos amis !",
            textEs: "Agáchate tras un mueble y susurra durante 30 segundos un documental salvaje observando las costumbres raras de tus amigos.",
            mood: .happy, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .actItOut, intensity: 3, emoji: "✈️",
            titleEn: "Chaotic Flight Attendant", titleFr: "Steward en Panique", titleEs: "Sobrecargo en Caos",
            textEn: "Perform a 30 second safety briefing for this room warning passengers about turbulence, bad jokes, and emergency snack exits!",
            textFr: "Faites les consignes de sécurité de l'avion pendant 30 secondes en alertant sur les turbulences et les blagues douteuses !",
            textEs: "Da las instrucciones de vuelo por 30 segundos advirtiendo sobre turbulencias, malos chistes y salidas de emergencia.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .actItOut, intensity: 4, emoji: "🎤",
            titleEn: "Terrible Stand Up Set", titleFr: "Stand Up Catastrophique", titleEs: "Comediante Desastroso",
            textEn: "Perform 30 seconds of intentionally awful dad jokes while acting like you are killing it at a sold out comedy special!",
            textFr: "Enchaînez 30 secondes de blagues nulles volontaires avec l'assurance d'une superstar remplissant un stade !",
            textEs: "Haz 30 segundos de chistes malísimos a propósito actuando como si estuvieras triunfando en un estadio lleno.",
            mood: .dizzy, timerSeconds: 30
        ),
        WheelOutcome(
            type: .happy, category: .actItOut, intensity: 1, emoji: "🕵️",
            titleEn: "Paranoid Double Agent", titleFr: "Agent Double Parano", titleEs: "Agente Doble Paranoico",
            textEn: "Spend 30 seconds trying to discretely hand an imaginary top secret microfilm to another player while acting maximally suspicious!",
            textFr: "Passez 30 secondes à tenter de remettre discrètement un microfilm imaginaire à un joueur de la façon la plus suspecte possible !",
            textEs: "Pasa 30 segundos intentando entregar en secreto un microfilm imaginario a otro jugador viéndote súper sospechoso.",
            mood: .sus, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .actItOut, intensity: 3, emoji: "🔮",
            titleEn: "Dramatic Exorcism of Bad Luck", titleFr: "Exorcisme de la Malchance", titleEs: "Exorcismo de Mala Suerte",
            textEn: "Wave your hands mystically for 30 seconds banishing all bad luck, ghosting texts, and awkward silences from this room forever!",
            textFr: "Agitez les mains avec gravité pendant 30 secondes pour bannir toute malchance et tout silence gênant de cette pièce !",
            textEs: "Mueve las manos con misticismo durante 30 segundos expulsando toda la mala suerte y los silencios incómodos de esta sala.",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .actItOut, intensity: 4, isGroupChallenge: true, emoji: "🎬",
            titleEn: "Silent Movie Heist", titleFr: "Braquage Muet", titleEs: "Robo de Cine Mudo",
            textEn: "GROUP: Zero words allowed! Everyone has 30 seconds to act out a chaotic bank heist together using only exaggerated silent movie faces!",
            textFr: "GROUPE : Zéro parole ! Vous avez 30 secondes pour mimer tous ensemble un braquage chaotique façon cinéma muet !",
            textEs: "GRUPO: ¡Cero palabras! Todos tienen 30 segundos para actuar juntos un robo caótico usando solo gestos de cine mudo.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .actItOut, intensity: 3, emoji: "🎻",
            titleEn: "Tragic Soap Monologue", titleFr: "Tirade Tragique", titleEs: "Monólogo Trágico",
            textEn: "Stare wistfully at a blank wall or window for 30 seconds and deliver a tragic monologue about the one taco that got away.",
            textFr: "Regardez au loin avec mélancolie pendant 30 secondes en déclamant un monologue tragique sur le taco perdu de votre vie.",
            textEs: "Mira al horizonte con melancolía durante 30 segundos dando un monólogo trágico sobre el taco que dejaste ir.",
            mood: .sus, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .actItOut, intensity: 4, emoji: "🧑‍⚖️",
            titleEn: "Supreme Judge of Vibes", titleFr: "Juge Suprême de l'Ambiance", titleEs: "Juez Supremo de Vibras",
            textEn: "Bang an imaginary gavel and spend 30 seconds sentencing three players here to absurd, harmless punishments for their crimes tonight!",
            textFr: "Frappez un marteau imaginaire et condamnez pendant 30 secondes trois joueurs à des peines absurdes pour leurs crimes de la soirée !",
            textEs: "Golpea un mazo imaginario y pasa 30 segundos sentenciando a tres jugadores a castigos absurdos por sus crímenes de hoy.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .happy, category: .actItOut, intensity: 2, emoji: "🏋️‍♂️",
            titleEn: "Invisible Tug of War", titleFr: "Tir à la Corde Invisible", titleEs: "Cuerda Invisible",
            textEn: "Grab an invisible rope with the player across from you and battle through a dramatic 30 second tug of war until someone 'falls in the mud'!",
            textFr: "Saisissez une corde invisible avec le joueur d'en face et livrez 30 secondes de tir à la corde épique !",
            textEs: "Agarra una cuerda invisible con el jugador de enfrente y luchen 30 segundos de tira y afloja súper dramático.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .actItOut, intensity: 4, emoji: "👽",
            titleEn: "Alien Ambassador Speech", titleFr: "Ambassadeur Galactique", titleEs: "Embajador Galáctico",
            textEn: "Address the humans in this room for 30 seconds explaining why Earth failed its galactic inspection after you observed this friend group!",
            textFr: "Expliquez pendant 30 secondes aux humains pourquoi la Terre a raté son inspection galactique à cause de ce groupe d'amis !",
            textEs: "Explica durante 30 segundos por qué la Tierra reprobó su inspección galáctica después de observar a este grupo de amigos.",
            mood: .wow, timerSeconds: 30
        )
    ]

    // MARK: 5. BRUTAL TRUTHS (18 Challenges)
    private static let brutalTruthsOutcomes: [WheelOutcome] = [
        WheelOutcome(
            type: .chaos, category: .brutalTruths, intensity: 3, emoji: "💣",
            titleEn: "Biggest Lie You Got Away With", titleFr: "Plus Gros Mensonge Impuni", titleEs: "Mayor Mentira Impune",
            textEn: "Confess the boldest, most outrageous lie you ever told a boss, teacher, or parent that worked 100% without getting caught!",
            textFr: "Avouez le plus gros mensonge raconté à un prof, patron ou parent qui est passé comme une lettre à la poste !",
            textEs: "¡Confiesa la mentira más grande y atrevida que le dijiste a un jefe, maestro o padre y con la que te saliste con la tuya!",
            mood: .wow
        ),
        WheelOutcome(
            type: .chaos, category: .brutalTruths, intensity: 4, emoji: "👀",
            titleEn: "Brutal First Impression", titleFr: "Première Impression Sans Filtre", titleEs: "Primera Impresión Sin Filtro",
            textEn: "Look the player to your left dead in the eye and reveal your unfiltered, brutally honest first impression the day you met them!",
            textFr: "Regardez votre voisin de gauche dans les yeux et avouez votre toute première impression sans filtre le jour de votre rencontre !",
            textEs: "¡Mira a los ojos a tu vecino izquierdo y revela tu primera impresión totalmente honesta el día que lo conociste!",
            mood: .sus
        ),
        WheelOutcome(
            type: .chaos, category: .brutalTruths, intensity: 3, emoji: "🚩",
            titleEn: "Your Biggest Red Flag", titleFr: "Votre Pire Défaut Caché", titleEs: "Tu Mayor Bandera Roja",
            textEn: "Admit your own funniest, most undeniable everyday red flag, and let the room vote if they were already thinking of an even bigger one!",
            textFr: "Avouez votre plus gros défaut comique au quotidien et laissez le groupe voter s'ils en avaient un pire en tête !",
            textEs: "¡Admite tu mayor defecto gracioso del día a día y deja que el grupo vote si ya pensaban en otro peor!",
            mood: .dizzy
        ),
        WheelOutcome(
            type: .chaos, category: .brutalTruths, intensity: 2, emoji: "📱",
            titleEn: "Real Screen Time Expose", titleFr: "Vrai Temps d'Écran", titleEs: "Tiempo en Pantalla Real",
            textEn: "Pull up your phone's daily Screen Time average right now and read the exact hours and #1 app aloud to the group!",
            textFr: "Ouvrez le Temps d'écran de votre téléphone maintenant et annoncez votre moyenne quotidienne exacte et votre appli numéro 1 !",
            textEs: "¡Abre ahora mismo el Tiempo en Pantalla de tu celular y lee en voz alta tu promedio diario exacto y tu app número 1!",
            mood: .wow
        ),
        WheelOutcome(
            type: .chaos, category: .brutalTruths, intensity: 3, emoji: "🔇",
            titleEn: "Pettiest Mute or Unfollow", titleFr: "Raison la Plus Mesquine", titleEs: "Motivo Más Mezquino",
            textEn: "Confess the absolute pettiest reason you have ever muted someone's stories or dodged hanging out with them!",
            textFr: "Avouez la raison la plus mesquine pour laquelle vous avez masqué les stories de quelqu'un ou esquivé une sortie !",
            textEs: "¡Confiesa la razón más insignificante por la que silenciaste las historias de alguien o evitaste salir!",
            mood: .sus
        ),
        WheelOutcome(
            type: .chaos, category: .brutalTruths, intensity: 4, emoji: "🤥",
            titleEn: "Fake Sick Day Story", titleFr: "Faux Arrêt Maladie", titleEs: "Día Enfermo Falso",
            textEn: "Spill the full story of the fakest excuse you ever gave to ditch school, work, or a major event, including the fake voice if you used one!",
            textFr: "Racontez votre excuse bidon la plus élaborée pour sécher les cours, le travail ou une soirée, avec l'imitation de la voix malade !",
            textEs: "Cuenta la excusa más falsa y elaborada que diste para faltar a clases, trabajo o un evento, ¡incluyendo la voz enferma!",
            mood: .party
        ),
        WheelOutcome(
            type: .chaos, category: .brutalTruths, intensity: 3, emoji: "💸",
            titleEn: "Most Embarrassing Purchase", titleFr: "Pire Achat Regretté", titleEs: "Peor Compra Impulsiva",
            textEn: "Reveal the dumbest amount of money you ever wasted on something completely useless that you hid from everyone!",
            textFr: "Avouez la dépense la plus stupide et inutile que vous ayez jamais faite sans oser le dire à personne !",
            textEs: "¡Revela el gasto más absurdo e inútil que hayas hecho en tu vida y que ocultaste a todos!",
            mood: .dizzy
        ),
        WheelOutcome(
            type: .happy, category: .brutalTruths, intensity: 1, emoji: "🤡",
            titleEn: "Irrational Confidence", titleFr: "Confiance Absurde", titleEs: "Confianza Irracional",
            textEn: "What extreme crisis (landing a plane, outsmarting a detective, winning a cooking show) are you delusionally convinced you could pull off?",
            textFr: "Quel exploit insensé (poser un avion, gagner Top Chef sans cuisiner) êtes vous persuadé de réussir au talent ?",
            textEs: "¿Qué hazaña absurda (aterrizar un avión o ganar un concurso de cocina) juras con total delirio que lograrías?",
            mood: .happy
        ),
        WheelOutcome(
            type: .chaos, category: .brutalTruths, intensity: 4, emoji: "💬",
            titleEn: "Side Chat Confession", titleFr: "Vérité sur le Groupe", titleEs: "Confesión del Grupo",
            textEn: "Who in this room takes the longest to reply, who sends 14 messages in a row, and who only shows up when food is mentioned?",
            textFr: "Qui ici met trois jours à répondre, qui envoie 14 messages d'affilée et qui n'apparaît que quand on parle de manger ?",
            textEs: "¿Quién aquí tarda días en responder, quién manda 14 mensajes seguidos y quién solo aparece cuando hay comida?",
            mood: .wow
        ),
        WheelOutcome(
            type: .chaos, category: .brutalTruths, intensity: 3, emoji: "🎭",
            titleEn: "Biggest Pretend Moment", titleFr: "Plus Gros Bluff", titleEs: "Tu Mayor Farol",
            textEn: "Confess a time you nodded along pretending to be an expert on something for way too long until it was too late to admit the truth!",
            textFr: "Racontez la fois où vous avez fait semblant de connaître un sujet trop longtemps jusqu'au point de non retour !",
            textEs: "Cuenta la vez que fingiste saber muchísimo de un tema por tanto tiempo que ya era imposible admitir la verdad.",
            mood: .sus
        ),
        WheelOutcome(
            type: .chaos, category: .brutalTruths, intensity: 4, emoji: "⚡",
            titleEn: "Controversial Opinion Drop", titleFr: "Opinion Qui Fâche", titleEs: "Opinión Explosiva",
            textEn: "Drop a harmless opinion you hold so strongly that you are ready to defend it against the entire room for 30 seconds right now!",
            textFr: "Lancez une opinion tranchée mais innocente et défendez la seul contre tout le groupe pendant 30 secondes !",
            textEs: "¡Suelta una opinión polémica e inocente y defiéndela tú solo contra toda la sala durante 30 segundos!",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .brutalTruths, intensity: 2, emoji: "🙈",
            titleEn: "Public Cringe Memory", titleFr: "Souvenir Qui Fait Grincer", titleEs: "Recuerdo Más Incómodo",
            textEn: "Share the single cringe memory that still randomly ambushes your brain at 2 AM right before you fall asleep!",
            textFr: "Racontez LE souvenir gênant qui revient vous hanter sans prévenir à 2 heures du matin avant de dormir !",
            textEs: "¡Comparte ESE recuerdo vergonzoso que todavía te ataca la mente a las 2 de la mañana antes de dormir!",
            mood: .dizzy
        ),
        WheelOutcome(
            type: .chaos, category: .brutalTruths, intensity: 3, emoji: "🍽️",
            titleEn: "Criminal Food Habit", titleFr: "Habitude Culinaire Interdite", titleEs: "Hábito Culinario Prohibido",
            textEn: "Confess the most questionable midnight snack or weird food combination you genuinely eat and enjoy behind closed doors!",
            textFr: "Avouez le snack de minuit ou mélange bizarre que vous mangez secrètement avec un plaisir assumé !",
            textEs: "Confiesa el antojo nocturno o mezcla extraña de comida que disfrutas en secreto cuando nadie te ve.",
            mood: .sus
        ),
        WheelOutcome(
            type: .chaos, category: .brutalTruths, intensity: 4, emoji: "🕵️",
            titleEn: "Social Media Detective", titleFr: "Enquêteur des Réseaux", titleEs: "Detective de Redes",
            textEn: "Admit the deepest internet rabbit hole or profile deep dive you ever went down, and confess if you almost accidentally tapped Like!",
            textFr: "Avouez votre enquête la plus poussée sur les réseaux sociaux et si vous avez failli lâcher un Like accidentel !",
            textEs: "Admite la investigación más profunda que hiciste en redes sociales ¡y si casi das Like por accidente!",
            mood: .wow
        ),
        WheelOutcome(
            type: .happy, category: .brutalTruths, intensity: 2, emoji: "🏅",
            titleEn: "Secret Ego Flex", titleFr: "Fierté Secrète", titleEs: "Orgullo Secreto",
            textEn: "Admit one completely random, pointless thing you secretly believe you do better than every single person in this room!",
            textFr: "Avouez une chose totalement inutile que vous pensez secrètement mieux réussir que tout le monde dans cette pièce !",
            textEs: "¡Admite algo totalmente aleatorio e inútil que en secreto crees hacer mejor que todos en esta sala!",
            mood: .party
        ),
        WheelOutcome(
            type: .chaos, category: .brutalTruths, intensity: 3, emoji: "🎁",
            titleEn: "Fake Smile Gift", titleFr: "Cadeau Sourire Forcé", titleEs: "Regalo con Sonrisa Falsa",
            textEn: "Describe the strangest gift you ever had to open in front of someone while pretending it was the best thing you had ever seen!",
            textFr: "Décrivez le cadeau le plus bizarre que vous avez ouvert en jouant la joie absolue devant tout le monde !",
            textEs: "Describe el regalo más extraño que abriste fingiendo frente a todos que era lo mejor de tu vida.",
            mood: .dizzy
        ),
        WheelOutcome(
            type: .chaos, category: .brutalTruths, intensity: 4, emoji: "🚨",
            titleEn: "Worst Advice Ever Taken", titleFr: "Pire Conseil Suivi", titleEs: "Peor Consejo Seguido",
            textEn: "Tell the story of the worst piece of advice you actually listened to and the hilarious disaster it immediately caused!",
            textFr: "Racontez le pire conseil que vous ayez réellement suivi et la catastrophe comique qui a suivi !",
            textEs: "Cuenta el peor consejo al que realmente hiciste caso y el desastre gracioso que provocó al instante.",
            mood: .wow
        ),
        WheelOutcome(
            type: .chaos, category: .brutalTruths, intensity: 4, emoji: "🪞",
            titleEn: "Mirror Pep Talk Expose", titleFr: "Discours Devant le Miroir", titleEs: "Discurso Frente al Espejo",
            textEn: "Reenact for 30 seconds the most dramatic pep talk or fake argument victory you have ever rehearsed in the shower or mirror!",
            textFr: "Rejouez pendant 30 secondes la répartie géniale ou dispute gagnée que vous avez répétée seul sous la douche !",
            textEs: "Recrea durante 30 segundos la discusión imaginaria o discurso épico que ensayaste solo en la ducha.",
            mood: .party, timerSeconds: 30
        )
    ]

    // MARK: 6. FRIENDSHIP UNDER PRESSURE (18 Challenges)
    private static let friendshipUnderPressureOutcomes: [WheelOutcome] = [
        WheelOutcome(
            type: .chaos, category: .friendshipUnderPressure, intensity: 4, emoji: "🏦",
            titleEn: "Heist Crew Lineup", titleFr: "Casting du Braquage", titleEs: "Equipo del Atraco",
            textEn: "Look around and assign every role aloud: Mastermind, Getaway Driver, Tech Hacker, and the person who accidentally locks the keys inside!",
            textFr: "Attribuez les rôles en face : le Cerveau, le Pilote, le Hacker et celui qui enferme accidentellement les clés dans la voiture !",
            textEs: "Asigna roles a la cara: el Cerebro, el Conductor, el Hacker y quien deja las llaves encerradas en el auto por error.",
            mood: .party
        ),
        WheelOutcome(
            type: .chaos, category: .friendshipUnderPressure, intensity: 3, emoji: "⚖️",
            titleEn: "One Phone Call From Jail", titleFr: "Un Seul Appel d'Urgence", titleEs: "Una Sola Llamada",
            textEn: "You get one emergency call at 3 AM after a ridiculous misunderstanding. Who here do you call first, and who would sleep right through it?",
            textFr: "Un seul appel d'urgence à 3h du matin : qui appelez vous ici en premier, et qui continuerait de ronfler paisiblement ?",
            textEs: "Una llamada de emergencia a las 3 AM: ¿a quién de aquí llamas primero y quién seguiría roncando sin enterarse?",
            mood: .wow
        ),
        WheelOutcome(
            type: .chaos, category: .friendshipUnderPressure, intensity: 4, emoji: "📊",
            titleEn: "Survival Power Ranking", titleFr: "Classement Survie en Forêt", titleEs: "Ranking de Supervivencia",
            textEn: "You have 30 seconds to rank the players in this room from surviving longest in the wilderness down to giving up in 15 minutes!",
            textFr: "Vous avez 30 secondes pour classer les joueurs ici du meilleur survivant en forêt à celui qui abandonne en 15 minutes !",
            textEs: "¡Tienes 30 segundos para ordenar a todos aquí desde quien sobreviviría más en la selva hasta quien se rinde en 15 minutos!",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .friendshipUnderPressure, intensity: 3, isGroupChallenge: true, emoji: "👆",
            titleEn: "Point Vote: Accidental Cult Leader", titleFr: "Vote : Gourou Accidentel", titleEs: "Voto: Líder por Accidente",
            textEn: "GROUP VOTE: Count 3, 2, 1 and point to who here could accidentally start a bizarre movement just through sheer confidence!",
            textFr: "VOTE GROUPE : À 3, 2, 1, pointez qui ici pourrait lancer un mouvement absurde uniquement grâce à son aplomb !",
            textEs: "VOTO GRUPAL: Cuenten 3, 2, 1 y señalen quién aquí iniciaría un movimiento absurdo por pura labia y seguridad.",
            mood: .party
        ),
        WheelOutcome(
            type: .chaos, category: .friendshipUnderPressure, intensity: 3, emoji: "🎂",
            titleEn: "Banned Event Planner", titleFr: "Organisateur Interdit", titleEs: "Organizador Prohibido",
            textEn: "Point to the one friend here you would trust to plan your dream vacation, and the one who would book flights to the wrong continent!",
            textFr: "Désignez l'ami à qui vous confiez vos vacances de rêve, et celui qui réserverait des billets pour le mauvais continent !",
            textEs: "Señala a quién le confiarías organizar el viaje de tus sueños y quién compraría vuelos al continente equivocado.",
            mood: .sus
        ),
        WheelOutcome(
            type: .chaos, category: .friendshipUnderPressure, intensity: 4, emoji: "👗",
            titleEn: "Blind Wardrobe Swap", titleFr: "Échange de Garde Robe", titleEs: "Intercambio de Clóset",
            textEn: "If one person in this room had to dress you for a major TV interview tomorrow without your input, who gets the job and who is banned?",
            textFr: "Si quelqu'un ici devait choisir votre tenue pour passer à la télé demain sans votre avis, qui choisissez vous et qui est banni ?",
            textEs: "Si alguien aquí debiera vestirte mañana para salir en televisión sin opinar, ¿a quién eliges y a quién vetas?",
            mood: .wow
        ),
        WheelOutcome(
            type: .chaos, category: .friendshipUnderPressure, intensity: 3, isGroupChallenge: true, emoji: "🚨",
            titleEn: "Point Vote: FBI Most Confused", titleFr: "Vote : Suspect Maladroit", titleEs: "Voto: Sospechoso Nervioso",
            textEn: "GROUP VOTE: On 3, 2, 1 everyone points to who looks guilty at airport security even when carrying nothing but snacks and socks!",
            textFr: "VOTE GROUPE : À 3, 2, 1 pointez qui a l'air coupable à la douane même avec une valise remplie de chaussettes !",
            textEs: "VOTO GRUPAL: A la cuenta de 3, 2, 1 señalen quién parece culpable en el aeropuerto aunque solo lleve calcetines.",
            mood: .dizzy
        ),
        WheelOutcome(
            type: .chaos, category: .friendshipUnderPressure, intensity: 4, emoji: "🧠",
            titleEn: "High Speed Friend Trivia", titleFr: "Quiz Ami sous Pression", titleEs: "Trivia Rápida de Amistad",
            textEn: "Pick any friend here: they ask you 4 rapid questions about their life in 30 seconds. Every miss costs you 5 dramatic squats!",
            textFr: "Un ami vous pose 4 questions express sur lui en 30 secondes. Chaque mauvaise réponse vaut 5 squats dramatiques !",
            textEs: "Un amigo te hace 4 preguntas rápidas sobre su vida en 30 segundos. ¡Cada error cuesta 5 sentadillas dramáticas!",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .friendshipUnderPressure, intensity: 3, emoji: "🤫",
            titleEn: "Vault vs Megaphone", titleFr: "Coffre Fort ou Mégaphone", titleEs: "Bóveda o Megáfono",
            textEn: "Declare openly: who in this circle is a locked titanium vault with secrets, and who is basically a live breaking news broadcast?",
            textFr: "Annoncez le : qui ici est un coffre fort absolu pour les secrets, et qui est une chaîne d'info en continu ?",
            textEs: "Dilo de frente: ¿quién aquí es una bóveda blindada para los secretos y quién es prácticamente un noticiero en vivo?",
            mood: .sus
        ),
        WheelOutcome(
            type: .chaos, category: .friendshipUnderPressure, intensity: 2, emoji: "🚗",
            titleEn: "12 Hour Road Trip Verdict", titleFr: "Verdict Road Trip 12h", titleEs: "Viaje en Auto de 12 Horas",
            textEn: "Pick your ideal passenger princess for a 12 hour drive, and expose who here would ask to stop for snacks every 18 minutes!",
            textFr: "Choisissez votre copilote idéal pour 12 heures de route, et dénoncez qui réclamerait une pause snack toutes les 18 minutes !",
            textEs: "Elige a tu copiloto ideal para manejar 12 horas y revela quién pediría parar por comida cada 18 minutos.",
            mood: .happy
        ),
        WheelOutcome(
            type: .chaos, category: .friendshipUnderPressure, intensity: 4, isGroupChallenge: true, emoji: "🏝️",
            titleEn: "Vote Someone Off the Island", titleFr: "Conseil d'Élimination", titleEs: "Consejo de Eliminación",
            textEn: "GROUP: You have 30 seconds to debate like a reality TV tribal council who gets voted off the luxury yacht first for causing chaos!",
            textFr: "GROUPE : 30 secondes de conseil façon téléréalité pour débattre de qui serait éliminé du yacht en premier pour excès de chaos !",
            textEs: "GRUPO: ¡30 segundos de consejo estilo reality show debatiendo a quién expulsan primero del yate por caótico!",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .friendshipUnderPressure, intensity: 3, emoji: "💼",
            titleEn: "CEO vs Intern", titleFr: "PDG ou Stagiaire", titleEs: "Director o Becario",
            textEn: "If this entire friend group started a company tomorrow, name the CEO, the HR nightmare, and who gets fired before lunch on Day 1!",
            textFr: "Si ce groupe créait une entreprise demain, désignez le PDG, le cauchemar des RH et celui qui se fait virer avant midi !",
            textEs: "Si este grupo abriera una empresa mañana, nombra al Director, a la pesadilla de recursos humanos y a quien despiden el primer día.",
            mood: .wow
        ),
        WheelOutcome(
            type: .happy, category: .friendshipUnderPressure, intensity: 2, emoji: "🎤",
            titleEn: "Roast Then Toast", titleFr: "Vanne puis Hommage", titleEs: "Broma y Homenaje",
            textEn: "Spend 30 seconds giving the person across from you one razor sharp playful roast followed immediately by a heartfelt tribute!",
            textFr: "En 30 secondes, lancez une vanne bien sentie au joueur d'en face suivie immédiatement d'un hommage sincère !",
            textEs: "En 30 segundos lanza una broma afilada y divertida al jugador de enfrente seguida de un elogio genuino.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .friendshipUnderPressure, intensity: 4, emoji: "🏠",
            titleEn: "Haunted House Shield", titleFr: "Bouclier Maison Hantée", titleEs: "Escudo en Casa Embrujada",
            textEn: "Admit which friend here you would bravely protect in a haunted house, and which friend you would push forward first to check a noise!",
            textFr: "Avouez quel ami ici vous protégeriez dans un manoir hanté, et lequel vous enverriez devant vérifier un bruit suspect !",
            textEs: "Admite a qué amigo protegerías en una casa embrujada y a cuál empujarías primero para revisar un ruido extraño.",
            mood: .dizzy
        ),
        WheelOutcome(
            type: .chaos, category: .friendshipUnderPressure, intensity: 3, emoji: "💡",
            titleEn: "Best vs Chaotic Advice", titleFr: "Sage ou Conseiller du Chaos", titleEs: "Sabio vs Caótico",
            textEn: "Point to who you call when you want smart, mature advice, and point to who you call when you want someone to support your bad idea!",
            textFr: "Montrez qui vous appelez pour un conseil sage, et qui vous appelez pour valider une mauvaise idée !",
            textEs: "Señala a quién llamas cuando buscas un consejo sabio y a quién cuando quieres que apoyen tu mala idea.",
            mood: .sus
        ),
        WheelOutcome(
            type: .chaos, category: .friendshipUnderPressure, intensity: 4, isGroupChallenge: true, emoji: "🎬",
            titleEn: "Point Vote: Wins a Game Show", titleFr: "Vote : Vainqueur Télé", titleEs: "Voto: Ganador de Concurso",
            textEn: "GROUP VOTE: On 3, 2, 1 point to who would ruthlessly bluff their way to winning $1,000,000 on a strategy game show!",
            textFr: "VOTE GROUPE : À 3, 2, 1 pointez qui blufferait tout le monde sans pitié pour gagner un jeu télé stratégique !",
            textEs: "VOTO GRUPAL: A la cuenta de 3, 2, 1 señalen quién engañaría a todos estratégicamente para ganar un millón en televisión.",
            mood: .wow
        ),
        WheelOutcome(
            type: .happy, category: .friendshipUnderPressure, intensity: 1, emoji: "🏅",
            titleEn: "Brutally Specific Awards", titleFr: "Trophées Ultra Précis", titleEs: "Premios Ultra Específicos",
            textEn: "Invent and hand out three absurdly specific awards to three people in this room in 30 seconds!",
            textFr: "Inventez et remettez en 30 secondes trois trophées absurdement précis à trois joueurs présents !",
            textEs: "Inventa y entrega en 30 segundos tres premios ridículamente específicos a tres personas de esta sala.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .friendshipUnderPressure, intensity: 4, emoji: "🔄",
            titleEn: "24 Hour Life Swap", titleFr: "Échange de Vie Express", titleEs: "Intercambio de Vida",
            textEn: "Pick one friend here to swap lives with tomorrow and spend 30 seconds announcing the exact chaotic changes you would make by noon!",
            textFr: "Choisissez un ami avec qui échanger votre vie demain et annoncez en 30 secondes tout ce que vous changeriez avant midi !",
            textEs: "Elige a un amigo para cambiar de vida mañana y anuncia en 30 segundos los cambios caóticos que harías antes del mediodía.",
            mood: .party, timerSeconds: 30
        )
    ]

    // MARK: 7. PURE CHAOS (18 Challenges)
    private static let pureChaosOutcomes: [WheelOutcome] = [
        WheelOutcome(
            type: .chaos, category: .pureChaos, intensity: 3, emoji: "🙃",
            titleEn: "Upside Down", titleFr: "À l’envers", titleEs: "Del Revés",
            textEn: "REALITY INVERTED! The wheel flipped upside down, so for 2 full rounds you must say the exact opposite of what you mean at all times!",
            textFr: "RÉALITÉ INVERSÉE ! La roue est retournée : pendant 2 tours dites exactement le contraire de ce que vous pensez !",
            textEs: "¡REALIDAD INVERTIDA! La rueda se volteó: durante 2 rondas completas debes decir exactamente lo opuesto de lo que piensas.",
            mood: .dizzy
        ),
        WheelOutcome(
            type: .chaos, category: .pureChaos, intensity: 4, emoji: "⚡",
            titleEn: "Double Spin Fusion", titleFr: "Fusion Double Lancer", titleEs: "Fusión de Doble Giro",
            textEn: "MAXIMUM OVERDRIVE! Spin the wheel twice more right now and perform BOTH resulting challenges at the exact same time!",
            textFr: "SURCHARGE MAXIMALE ! Relancez la roue deux fois et réalisez LES DEUX défis simultanément !",
            textEs: "¡SOBRECARGA MÁXIMA! Gira la rueda dos veces más ahora mismo y cumple AMBOS retos al mismo tiempo.",
            mood: .wow
        ),
        WheelOutcome(
            type: .chaos, category: .pureChaos, intensity: 3, emoji: "🎯",
            titleEn: "Sniper Redirect", titleFr: "Tir de Précision", titleEs: "Francotirador del Caos",
            textEn: "IMMUNITY! Spin the wheel again immediately, and before it stops, point to ANY victim in the room who must take that challenge!",
            textFr: "IMMUNITÉ ! Relancez la roue immédiatement et désignez avant l'arrêt la victime qui devra relever le défi !",
            textEs: "¡INMUNIDAD! Gira la rueda de nuevo ya y antes de que frene señala a CUALQUIER víctima para que cumpla ese reto.",
            mood: .party
        ),
        WheelOutcome(
            type: .chaos, category: .pureChaos, intensity: 3, isGroupChallenge: true, emoji: "🔄",
            titleEn: "Total Seat Scramble", titleFr: "Tempête de Places", titleEs: "Caos de Asientos",
            textEn: "GROUP CHAOS: Everyone must switch seats within 30 seconds without speaking a single word! Last person seated takes the next spin!",
            textFr: "CHAOS GROUPE : 30 secondes pour tous changer de place en silence complet ! Le dernier assis prend le prochain tour !",
            textEs: "CAOS GRUPAL: ¡30 segundos para cambiar todos de asiento sin decir ni una palabra! El último en sentarse gira después.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .pureChaos, intensity: 3, emoji: "🚫",
            titleEn: "Forbidden Words Trap", titleFr: "Piège des Mots Interdits", titleEs: "Trampa de Palabras",
            textEn: "For 30 seconds the entire group interrogates you while you are strictly banned from saying Yes, No, Um, or Laughing!",
            textFr: "Pendant 30 secondes le groupe vous interroge avec interdiction formelle de dire Oui, Non, Euh, ou de rire !",
            textEs: "¡Durante 30 segundos todo el grupo te interroga mientras tienes prohibido decir Sí, No, Eh, o reírte!",
            mood: .sus, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .pureChaos, intensity: 4, isGroupChallenge: true, emoji: "🎭",
            titleEn: "Personality Swap Round", titleFr: "Échange de Personnalités", titleEs: "Cambio de Personalidad",
            textEn: "GROUP TWIST: For the next 2 rounds every single person must act, talk, and react exactly like the player sitting to their right!",
            textFr: "TWIST GROUPE : Pendant 2 tours chacun doit parler, réagir et se tenir exactement comme son voisin de droite !",
            textEs: "GIRO GRUPAL: ¡Durante las próximas 2 rondas todos deben hablar y actuar exactamente como la persona a su derecha!",
            mood: .wow
        ),
        WheelOutcome(
            type: .chaos, category: .pureChaos, intensity: 4, emoji: "👑",
            titleEn: "Supreme House Law", titleFr: "Nouvelle Loi Suprême", titleEs: "Nueva Ley Suprema",
            textEn: "Create one outrageous house rule (like saluting before speaking) that everyone must obey for 3 spins, or face group booing!",
            textFr: "Créez une règle absurde (comme saluer avant de parler) obligatoire pour tout le monde pendant les 3 prochains tours !",
            textEs: "¡Inventa una regla absurda (como saludar antes de hablar) obligatoria para toda la sala durante los próximos 3 giros!",
            mood: .party
        ),
        WheelOutcome(
            type: .chaos, category: .pureChaos, intensity: 3, isGroupChallenge: true, emoji: "🤫",
            titleEn: "Zero Laugh Lockdown", titleFr: "Zone Zéro Sourire", titleEs: "Zona Cero Risas",
            textEn: "GROUP: 30 second lockdown! Nobody may smile or laugh while you try every ridiculous face and sound you know to break them!",
            textFr: "GROUPE : 30 secondes interdit de sourire pendant que vous tentez toutes les grimaces et sons absurdes pour les faire craquer !",
            textEs: "GRUPO: ¡30 segundos prohibido sonreír mientras haces todos los sonidos y caras absurdas posibles para hacerlos caer!",
            mood: .dizzy, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .pureChaos, intensity: 3, emoji: "🎩",
            titleEn: "Dramatic Narrator Curse", titleFr: "Malédiction du Narrateur", titleEs: "Maldición del Narrador",
            textEn: "For 2 full rounds you must narrate your own life out loud in the third person before doing anything, even blinking or sitting!",
            textFr: "Pendant 2 tours vous devez annoncer chacune de vos actions à voix haute à la troisième personne avant de bouger !",
            textEs: "¡Por 2 rondas completas debes narrar en voz alta y en tercera persona todo lo que hagas antes de moverte!",
            mood: .sus
        ),
        WheelOutcome(
            type: .chaos, category: .pureChaos, intensity: 4, isGroupChallenge: true, emoji: "🌍",
            titleEn: "Global Accent Roulette", titleFr: "Roulette d'Accents", titleEs: "Ruleta de Acentos",
            textEn: "GROUP: Point clockwise so everyone assigns a ridiculous accent to their neighbor, and everyone keeps it for 30 seconds of debate!",
            textFr: "GROUPE : Chacun impose un accent absurde à son voisin de gauche et tout le monde débat ainsi pendant 30 secondes !",
            textEs: "GRUPO: ¡Cada uno asigna un acento absurdo a su vecino y todos debaten así durante 30 segundos!",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .pureChaos, intensity: 3, emoji: "🕵️",
            titleEn: "Undercover Code Phrase", titleFr: "Phrase Code Secrète", titleEs: "Frase Secreta Infiltrada",
            textEn: "Close your eyes while the group picks a weird word? No, YOU secretly pick a bizarre phrase and sneak it into chat twice within 3 rounds!",
            textFr: "Inventez secrètement une expression bizarre et glissez la deux fois dans la conversation d'ici 3 tours sans vous faire repérer !",
            textEs: "Elige en secreto una frase rarísima y métela dos veces en la conversación en las próximas 3 rondas sin que te descubran.",
            mood: .sus
        ),
        WheelOutcome(
            type: .chaos, category: .pureChaos, intensity: 2, isGroupChallenge: true, emoji: "📖",
            titleEn: "Unhinged One Word Story", titleFr: "Histoire Un Mot Chacun", titleEs: "Historia de Una Palabra",
            textEn: "GROUP: Go around the circle fast for 30 seconds building an insane heist story one word at a time. Whoever freezes loses!",
            textFr: "GROUPE : Construisez à toute vitesse pendant 30 secondes une histoire folle un mot par personne. Qui bloque a perdu !",
            textEs: "GRUPO: ¡Construyan a toda velocidad por 30 segundos una historia loca diciendo una palabra por persona!",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .pureChaos, intensity: 4, emoji: "🔊",
            titleEn: "Mandatory Sound Effects", titleFr: "Bruitages Obligatoires", titleEs: "Efectos de Sonido Obligatorios",
            textEn: "For 30 seconds the player to your left acts out their morning routine in silence while YOU supply loud, ridiculous sound effects!",
            textFr: "Pendant 30 secondes votre voisin mime son réveil en silence pendant que VOUS faites tous les bruitages exagérés à la bouche !",
            textEs: "Durante 30 segundos tu vecino actúa su rutina matutina en silencio mientras TÚ haces efectos de sonido exagerados.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .pureChaos, intensity: 3, emoji: "🎤",
            titleEn: "Sing Every Sentence", titleFr: "Comédie Musicale Forcée", titleEs: "Musical Obligatorio",
            textEn: "Until your next turn, you are trapped in a Broadway musical and must dramatically sing every single word that leaves your mouth!",
            textFr: "Jusqu'à votre prochain tour, vous êtes coincé dans une comédie musicale et devez chanter chaque mot que vous prononcez !",
            textEs: "¡Hasta tu próximo turno vives en un musical de Broadway y debes cantar con drama cada palabra que digas!",
            mood: .party
        ),
        WheelOutcome(
            type: .happy, category: .pureChaos, intensity: 2, isGroupChallenge: true, emoji: "🙌",
            titleEn: "Synchronized Wave", titleFr: "Ola de Stade Express", titleEs: "Ola de Estadio",
            textEn: "GROUP: Perform a looping stadium wave around the room at faster and faster speeds for 30 seconds until someone messes up the rhythm!",
            textFr: "GROUPE : Lancez une ola de stade de plus en plus rapide autour de la pièce pendant 30 secondes jusqu'à ce que quelqu'un se trompe !",
            textEs: "GRUPO: ¡Hagan una ola de estadio cada vez más rápida durante 30 segundos hasta que alguien pierda el ritmo!",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .pureChaos, intensity: 4, emoji: "⚖️",
            titleEn: "Chaos Duel Pick", titleFr: "Duel des Gladiateurs", titleEs: "Duelo del Caos",
            textEn: "Pick ANY two other players in the room and invent a ridiculous 30 second head to head contest for them to battle out right now!",
            textFr: "Choisissez DEUX autres joueurs et inventez leur un duel absurde de 30 secondes qu'ils doivent disputer immédiatement !",
            textEs: "¡Elige a DOS jugadores e invéntales un duelo absurdo de 30 segundos para que compitan ahora mismo!",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .pureChaos, intensity: 3, isGroupChallenge: true, emoji: "🤫",
            titleEn: "Dramatic Whisper Conspirators", titleFr: "Réunion Secrète Chuchotée", titleEs: "Conspiración en Susurros",
            textEn: "GROUP: For 30 seconds everyone huddles closer and speaks ONLY in ultra paranoid secret agent whispers about completely mundane topics!",
            textFr: "GROUPE : Pendant 30 secondes tout le monde parle uniquement en chuchotements d'espions paranos sur des sujets banals !",
            textEs: "GRUPO: ¡Durante 30 segundos todos hablan únicamente en susurros de espías paranoicos sobre temas súper normales!",
            mood: .sus, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .pureChaos, intensity: 4, emoji: "🌀",
            titleEn: "Reverse Compliment Ambush", titleFr: "Compliments Dramatiques", titleEs: "Halagos Furiosos",
            textEn: "Shout genuinely kind compliments at everyone in the room for 30 seconds using the angriest, most intense action movie tone possible!",
            textFr: "Crie des compliments très gentils à tout le monde pendant 30 secondes avec le ton le plus furieux d'un film d'action !",
            textEs: "¡Grita cumplidos súper amables a todos durante 30 segundos usando el tono más furioso e intenso de película de acción!",
            mood: .wow, timerSeconds: 30
        )
    ]

    // MARK: 8. DARE OR CONSEQUENCE (18 High Stakes Dares with Built In Consequences)
    private static let dareOrConsequenceOutcomes: [WheelOutcome] = [
        WheelOutcome(
            type: .chaos, category: .dareOrConsequence, intensity: 3, emoji: "🎤",
            titleEn: "30 Second Roast Freestyle", titleFr: "Freestyle Clash Amical", titleEs: "Rap Improvisado del Grupo",
            textEn: "Perform a 30 second freestyle rap roasting (playfully!) at least three people in this room while someone drops a table beat!",
            textFr: "Improvisez un rap de 30 secondes clashant gentiment au moins trois personnes ici sur un rythme tapé par le groupe !",
            textEs: "¡Improvisa un rap de 30 segundos bromeando sobre al menos tres personas de la sala mientras alguien marca el ritmo!",
            consequenceEn: "CONSEQUENCE: Stand in the center for 30 seconds being the group's human beatbox while they hype themselves up.",
            consequenceFr: "SANCTION : Faites du beatbox debout au milieu pendant 30 secondes pendant que le groupe s'ambiance.",
            consequenceEs: "CASTIGO: Párate al centro durante 30 segundos haciendo beatbox humano mientras el grupo festeja.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .dareOrConsequence, intensity: 4, emoji: "📞",
            titleEn: "Random Contact Mystery Call", titleFr: "Appel Mystère Haut Parleur", titleEs: "Llamada Sorpresa en Altavoz",
            textEn: "Call a friend on speakerphone and spend 30 seconds convincing them you just signed up for competitive professional yodeling!",
            textFr: "Appelez un ami en haut parleur et tentez pendant 30 secondes de le convaincre que vous vous lancez dans le yodel professionnel !",
            textEs: "¡Llama a un amigo en altavoz e intenta convencerlo por 30 segundos de que entraste a un campeonato profesional de canto tirolés!",
            consequenceEn: "CONSEQUENCE: Hand your phone to the player to your right so they can take 5 absurd dramatic selfies on your camera roll.",
            consequenceFr: "SANCTION : Confiez votre téléphone à votre voisin pour qu'il prenne 5 selfies ridicules dans votre galerie.",
            consequenceEs: "CASTIGO: Pasa tu celular a tu vecino derecho para que se tome 5 selfies ridículas en tu galería.",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .dareOrConsequence, intensity: 3, emoji: "📸",
            titleEn: "5th Photo Expose", titleFr: "Cinquième Photo Dévoilée", titleEs: "La Quinta Foto",
            textEn: "Show the entire room the exact 5th photo in your camera roll right now and spend 30 seconds explaining every detail in it!",
            textFr: "Montrez immédiatement la 5e photo de votre galerie au groupe et expliquez chaque détail pendant 30 secondes !",
            textEs: "¡Muestra ahora mismo la quinta foto exacta de tu galería al grupo y explica cada detalle durante 30 segundos!",
            consequenceEn: "CONSEQUENCE: Strike the most dramatic plank or wall sit pose you can manage while counting aloud to 20!",
            consequenceFr: "SANCTION : Tenez la chaise contre un mur en comptant fort jusqu'à 20 avec un air héroïque !",
            consequenceEs: "CASTIGO: ¡Haz sentadilla estática contra la pared contando fuerte hasta 20 con cara heroica!",
            mood: .sus, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .dareOrConsequence, intensity: 3, emoji: "🎭",
            titleEn: "Shakespearean Snack Reading", titleFr: "Tragédie des Ingrédients", titleEs: "Tragedia de Etiqueta",
            textEn: "Grab any nearby wrapper, bottle, or phone notification and perform it for 30 seconds like a weeping Shakespearean monarch!",
            textFr: "Lisez l'étiquette d'un paquet ou d'une bouteille pendant 30 secondes comme un roi tragique de Shakespeare en larmes !",
            textEs: "Lee los ingredientes de cualquier envase cercano durante 30 segundos como un rey trágico de Shakespeare llorando.",
            consequenceEn: "CONSEQUENCE: Address everyone in the room as 'My Supreme Overlord' before speaking for the next 2 full rounds.",
            consequenceFr: "SANCTION : Appelez tout le monde « Mon Seigneur Suprême » avant chaque phrase pendant 2 tours.",
            consequenceEs: "CASTIGO: Llama a todos «Mi Supremo Señor» antes de hablar durante las próximas 2 rondas completas.",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .dareOrConsequence, intensity: 4, emoji: "🕺",
            titleEn: "Solo Backup Dancer", titleFr: "Chorégraphie Solo Intense", titleEs: "Bailarín Principal",
            textEn: "Let the group hum any song and perform a 30 second full commitment pop star choreography in the center of the room!",
            textFr: "Le groupe fredonne un tube et vous exécutez 30 secondes de chorégraphie de pop star à fond au milieu du salon !",
            textEs: "¡El grupo tararea una canción y tú haces 30 segundos de coreografía intensa de estrella pop en el centro!",
            consequenceEn: "CONSEQUENCE: Stand behind the next spinner and act as their silent hype dancer during their entire next turn!",
            consequenceFr: "SANCTION : Restez debout derrière le prochain joueur pour danser en silence pendant tout son tour !",
            consequenceEs: "CASTIGO: ¡Párate detrás del siguiente jugador como su bailarín silencioso durante todo su turno!",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .dareOrConsequence, intensity: 3, emoji: "🗣️",
            titleEn: "Pitch Yourself as President", titleFr: "Campagne Électorale", titleEs: "Discurso de Presidente",
            textEn: "Deliver a passionate 30 second speech convincing this friend group why you deserve absolute leadership over all future group plans!",
            textFr: "Faites un discours enflammé de 30 secondes prouvant pourquoi vous méritez de décider de toutes les futures sorties du groupe !",
            textEs: "¡Da un discurso apasionado de 30 segundos convenciendo al grupo de por qué mereces decidir todos los planes futuros!",
            consequenceEn: "CONSEQUENCE: Kneel on one knee and formally knight the player to your left as the undisputed leader of the night.",
            consequenceFr: "SANCTION : Genou à terre, adoubez solennellement votre voisin de gauche comme chef incontesté de la soirée.",
            consequenceEs: "CASTIGO: Rodilla en tierra, nombra caballero a tu vecino izquierdo como líder indiscutible de la noche.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .dareOrConsequence, intensity: 4, emoji: "🎙️",
            titleEn: "Voice Note Roulette", titleFr: "Note Vocale Dramatique", titleEs: "Nota de Voz Dramática",
            textEn: "Record and send a harmless, ultra dramatic 30 second movie trailer voice note to a friend saying 'The eagle has landed. Bring snacks.'!",
            textFr: "Envoyez une note vocale dramatique de 30 secondes à un ami disant d'une voix grave : « L'aigle a atterri. Apporte les snacks. » !",
            textEs: "¡Envía una nota de voz dramática de 30 segundos a un amigo diciendo con voz grave: «El águila aterrizó. Trae botanas»!",
            consequenceEn: "CONSEQUENCE: Speak strictly in dramatic movie trailer voice in this room for the next 3 full spins!",
            consequenceFr: "SANCTION : Parlez uniquement avec une grosse voix de bande annonce pendant les 3 prochains tours !",
            consequenceEs: "CASTIGO: ¡Habla únicamente con voz profunda de tráiler de cine durante los próximos 3 giros!",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .dareOrConsequence, intensity: 3, emoji: "🫣",
            titleEn: "Blindfolded Taste Guess", titleFr: "Dégustation à l'Aveugle", titleEs: "Cata a Ciegas",
            textEn: "Close your eyes for 30 seconds while a friend hands you one normal snack or drink already on the table, and guess its exact flavor!",
            textFr: "Fermez les yeux 30 secondes pendant qu'un ami vous fait goûter un snack ou une boisson normale de la table et devinez tout !",
            textEs: "Cierra los ojos 30 segundos mientras un amigo te da a probar una botana o bebida normal de la mesa y adivina qué es.",
            consequenceEn: "CONSEQUENCE: Deliver a 30 second formal apology to the room for having trust issues with your own friends!",
            consequenceFr: "SANCTION : Présentez 30 secondes d'excuses officielles au groupe pour votre manque de confiance envers vos amis !",
            consequenceEs: "CASTIGO: ¡Da una disculpa formal de 30 segundos al grupo por desconfiar de tus propios amigos!",
            mood: .sus, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .dareOrConsequence, intensity: 4, isGroupChallenge: true, emoji: "🕺",
            titleEn: "Sudden Death Dance Off", titleFr: "Duel de Danse Ultime", titleEs: "Duelo Final de Baile",
            textEn: "Call out ANY player here for a 30 second all out goofy dance battle! The rest of the room roars to crown the champion!",
            textFr: "Défiez N'IMPORTE QUEL joueur pour 30 secondes de battle de danse déjantée ! Le reste du salon vote à l'applaudimètre !",
            textEs: "¡Reta a CUALQUIER jugador a una batalla de baile ridículo de 30 segundos! El resto de la sala vota con aplausos.",
            consequenceEn: "CONSEQUENCE: Refusing the battle means you must fan the challenger with an imaginary palm leaf for 1 full round.",
            consequenceFr: "SANCTION : Refuser le duel vous oblige à éventer votre adversaire avec une feuille imaginaire pendant 1 tour.",
            consequenceEs: "CASTIGO: Rechazar el duelo te obliga a abanicar a tu rival con una palma imaginaria durante 1 ronda.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .dareOrConsequence, intensity: 3, emoji: "🎬",
            titleEn: "Unbreakable Accent Interview", titleFr: "Interview Sans Craquer", titleEs: "Entrevista Sin Romper",
            textEn: "Let the group choose a ridiculous accent and survive a 30 second press conference about why you were spotted fleeing a bakery!",
            textFr: "Le groupe choisit un accent : tenez 30 secondes de conférence de presse expliquant votre fuite suspecte d'une boulangerie !",
            textEs: "¡El grupo elige un acento y debes aguantar 30 segundos de rueda de prensa explicando por qué huiste de una panadería!",
            consequenceEn: "CONSEQUENCE: You may only communicate using dramatic charades and facial expressions until your next turn!",
            consequenceFr: "SANCTION : Interdiction de parler : exprimez vous uniquement par mimes dramatiques jusqu'à votre prochain tour !",
            consequenceEs: "CASTIGO: ¡Prohibido hablar: comunícate solo con mímica dramática hasta que vuelva a tocarte!",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .dareOrConsequence, intensity: 2, emoji: "📢",
            titleEn: "Championship Locker Room Speech", titleFr: "Discours de Vestiaire", titleEs: "Arenga de Vestidor",
            textEn: "Pace around the group for 30 seconds delivering an intense coach speech like we are trailing by 20 points at halftime!",
            textFr: "Marchez devant le groupe pendant 30 secondes avec un discours de coach survolté comme à la mi temps d'une finale perdue !",
            textEs: "Camina frente al grupo durante 30 segundos dando una charla intensa de entrenador como si perdiéramos al medio tiempo.",
            consequenceEn: "CONSEQUENCE: Drop and give the group 10 dramatic slow motion jumping jacks while shouting 'TEAM SPIRIT!'",
            consequenceFr: "SANCTION : Faites 10 jumping jacks au ralenti en criant « ESPRIT D'ÉQUIPE ! »",
            consequenceEs: "CASTIGO: ¡Haz 10 saltos de tijera en cámara lenta gritando «ESPÍRITU DE EQUIPO»!",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .dareOrConsequence, intensity: 4, emoji: "📱",
            titleEn: "Last Screenshot Reveal", titleFr: "Dernière Capture d'Écran", titleEs: "Última Captura de Pantalla",
            textEn: "Open your Screenshots album, reveal the most recent harmless screenshot you took, and explain the full backstory in 30 seconds!",
            textFr: "Ouvrez votre dossier Captures d'écran, montrez la plus récente et racontez toute l'histoire derrière en 30 secondes !",
            textEs: "¡Abre tu carpeta de Capturas de pantalla, muestra la más reciente e inocente y cuenta toda la historia en 30 segundos!",
            consequenceEn: "CONSEQUENCE: Let every single player in the room ask you one rapid truth question that you must answer immediately.",
            consequenceFr: "SANCTION : Chaque joueur de la pièce vous pose une question vérité express à laquelle vous répondez sur le champ.",
            consequenceEs: "CASTIGO: Cada jugador de la sala te hace una pregunta rápida de verdad que debes responder al instante.",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .dareOrConsequence, intensity: 3, emoji: "🎶",
            titleEn: "Karaoke Chorus Belter", titleFr: "Refrain Karaoké à Fond", titleEs: "Coro de Karaoke a Gritos",
            textEn: "Let the group pick a famous throwback anthem and belt out 30 seconds of it using a bottle as a stadium mic with zero holding back!",
            textFr: "Le groupe choisit un tube culte : chantez le à pleins poumons pendant 30 secondes avec une bouteille en guise de micro !",
            textEs: "¡El grupo elige un clásico famoso y debes cantarlo a todo pulmón por 30 segundos usando una botella como micrófono!",
            consequenceEn: "CONSEQUENCE: Hum elevator background music softly for the room until the next wheel spin lands.",
            consequenceFr: "SANCTION : Fredonnez une petite musique d'ascenseur en fond sonore jusqu'à l'arrêt du prochain lancer.",
            consequenceEs: "CASTIGO: Tararea música suave de elevador para todo el grupo hasta que se detenga el próximo giro.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .dareOrConsequence, intensity: 4, emoji: "💼",
            titleEn: "Absurd Startup Shark Pitch", titleFr: "Pitch d'Invention Absurde", titleEs: "Venta de Invento Absurdo",
            textEn: "Combine two random objects in the room and pitch them for 30 seconds to the 'billionaire investors' here without laughing once!",
            textFr: "Combinez deux objets au hasard de la pièce et vendez cette invention pendant 30 secondes aux investisseurs sans rire !",
            textEs: "¡Combina dos objetos al azar de la sala y véndelos durante 30 segundos a los inversionistas sin reírte ni una vez!",
            consequenceEn: "CONSEQUENCE: Formally declare bankruptcy, empty your imaginary pockets, and bow deeply to every investor.",
            consequenceFr: "SANCTION : Déclarez faillite officiellement, videz vos poches imaginaires et saluez bas chaque investisseur.",
            consequenceEs: "CASTIGO: Declara bancarrota formalmente, vacía tus bolsillos imaginarios y haz reverencia a cada inversionista.",
            mood: .wow, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .dareOrConsequence, intensity: 3, emoji: "🧠",
            titleEn: "30 Second Compliment Sprint", titleFr: "Sprint de Compliments", titleEs: "Maratón de Cumplidos",
            textEn: "Look each person in the eye and shout two hyper specific, genuine compliments to EVERY player here before the 30 seconds end!",
            textFr: "Regardez chacun dans les yeux et donnez deux vrais compliments ultra précis à CHAQUE joueur avant la fin des 30 secondes !",
            textEs: "¡Mira a cada uno a los ojos y grita dos cumplidos genuinos y específicos a CADA jugador antes de que acaben los 30 segundos!",
            consequenceEn: "CONSEQUENCE: Stand up and perform 15 seconds of dramatic slow motion applause celebrating everyone else's greatness.",
            consequenceFr: "SANCTION : Debout, applaudissez au ralenti pendant 15 secondes pour célébrer le génie du reste du groupe.",
            consequenceEs: "CASTIGO: Ponte de pie y aplaude en cámara lenta por 15 segundos celebrando la grandeza del grupo.",
            mood: .happy, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .dareOrConsequence, intensity: 4, emoji: "🕵️",
            titleEn: "Alibi Interrogation", titleFr: "Alibi Sous Pression", titleEs: "Coartada Bajo Presión",
            textEn: "Survive 30 seconds of detective interrogation from the group about an imaginary bank robbery without contradicting a single detail!",
            textFr: "Survivez à 30 secondes d'interrogatoire croisé du groupe sur un braquage imaginaire sans jamais vous contredire !",
            textEs: "¡Sobrevive 30 segundos de interrogatorio policial del grupo sobre un robo imaginario sin contradecirte ni una vez!",
            consequenceEn: "CONSEQUENCE: Hold your wrists together in 'imaginary handcuffs' and plead guilty in a cartoon gangster voice!",
            consequenceFr: "SANCTION : Poignets joints en menottes imaginaires, plaidez coupable avec une voix de gangster de film !",
            consequenceEs: "CASTIGO: ¡Junta las muñecas con esposas imaginarias y declárate culpable con voz de gánster de película!",
            mood: .sus, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .dareOrConsequence, intensity: 4, emoji: "🎩",
            titleEn: "Fake Magician Masterpiece", titleFr: "Tour de Magie Désastreux", titleEs: "Mago Desastroso",
            textEn: "Perform a 30 second mind blowing 'magic trick' using a coin, card, or napkin with maximum Vegas showmanship even if it totally fails!",
            textFr: "Présentez pendant 30 secondes un tour de magie grandiose façon Las Vegas avec un objet banal, même s'il rate complètement !",
            textEs: "¡Presenta durante 30 segundos un truco de magia espectacular estilo Las Vegas con cualquier objeto aunque falle por completo!",
            consequenceEn: "CONSEQUENCE: Dramatically yell 'POOF, I HAVE VANISHED!' and hide behind a pillow until the next spin starts.",
            consequenceFr: "SANCTION : Criez « POUF, J'AI DISPARU ! » et cachez vous derrière un coussin jusqu'au prochain lancer.",
            consequenceEs: "CASTIGO: Grita «¡PUF, HE DESAPARECIDO!» y escóndete detrás de un cojín hasta el próximo giro.",
            mood: .party, timerSeconds: 30
        ),
        WheelOutcome(
            type: .chaos, category: .dareOrConsequence, intensity: 4, emoji: "👑",
            titleEn: "Main Character Finale", titleFr: "Final de Superstar", titleEs: "Gran Final de Estrella",
            textEn: "Command the room for 30 seconds delivering your 'farewell world tour' speech, blowing dramatic kisses, and taking three encores!",
            textFr: "Prenez la scène pendant 30 secondes pour votre discours d'adieu de tournée mondiale avec baisers lancés à la foule et trois rappels !",
            textEs: "¡Domina la sala por 30 segundos dando tu discurso de gira mundial de despedida, lanzando besos al aire y haciendo tres reverencias!",
            consequenceEn: "CONSEQUENCE: Place an imaginary crown on the player to your right and serve as their personal hype announcer next round.",
            consequenceFr: "SANCTION : Posez une couronne imaginaire sur votre voisin de droite et devenez son crieur officiel au prochain tour.",
            consequenceEs: "CASTIGO: Pon una corona imaginaria a tu vecino derecho y sé su presentador personal en la siguiente ronda.",
            mood: .party, timerSeconds: 30
        )
    ]

    // MARK: - Mascot Commentary Lines

    static var idleLines: [String] {
        switch LanguageManager.shared.currentLanguage {
        case .french:
            return ["Fais tourner !", "Prêt pour le chaos ?", "Qui ose tourner ?", "Allez, lance la roue !"]
        case .spanish:
            return ["¡Gírame!", "¿Listos para el caos?", "¿Quién se atreve?", "¡Dale, gira la rueda!"]
        case .english:
            return ["Spin me!", "Ready for chaos?", "Who dares spin next?", "Let the madness begin!"]
        }
    }

    static var spinLines: [String] {
        switch LanguageManager.shared.currentLanguage {
        case .french:
            return ["Youhouuu !", "Ça va être fou !", "Où ça va tomber ?", "Accrochez vos pixels !"]
        case .spanish:
            return ["¡Yujuuu!", "¡Esto se va a descontrolar!", "¿Dónde caerá?", "¡Agárrate a tus píxeles!"]
        case .english:
            return ["Wheeeee!", "Uh oh, brace yourself!", "Where will it land?", "Hold onto your pixels!"]
        }
    }

    static var happyLines: [String] {
        switch LanguageManager.shared.currentLanguage {
        case .french:
            return ["Défi relevé ?", "À vous la scène !", "C'est parti !", "Montrez ce que vous valez !"]
        case .spanish:
            return ["¿Aceptas el reto?", "¡El escenario es tuyo!", "¡A ver cómo lo haces!", "¡Con todo!"]
        case .english:
            return ["Challenge accepted?", "The stage is yours!", "Let's see it!", "Commit 100%!"]
        }
    }

    static var chaosLines: [String] {
        switch LanguageManager.shared.currentLanguage {
        case .french:
            return ["Chaos total !", "Je te l'avais dit !", "Aucune pitié !", "Bonne chance !"]
        case .spanish:
            return ["¡Caos absoluto!", "¡Te lo advertí!", "¡Sin piedad!", "¡¿Qué hemos hecho?!"]
        case .english:
            return ["Absolute chaos!", "No mercy this round!", "Haha, good luck!", "What have we done?!"]
        }
    }

    static var consequenceLines: [String] {
        switch LanguageManager.shared.currentLanguage {
        case .french:
            return ["Dégonflé ! Place à la sanction !", "Tu as refusé ? Voici la punition !", "Ohhh ! Sanction activée !"]
        case .spanish:
            return ["¡Te acobardaste! ¡Toma tu castigo!", "¿Rechazaste el reto? ¡Castigo activado!", "¡Uy! ¡A cumplir la consecuencia!"]
        case .english:
            return ["Chickened out?! Consequence unlocked!", "Refused the dare? Face the backup!", "No escaping the wheel!"]
        }
    }
}

// MARK: - Wheels Particle (Confetti)

struct WheelsConfettiParticle: Identifiable {
    let id = UUID()
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var rotation: Double
    var vr: Double
    var size: CGFloat
    var color: Color
    var opacity: Double
}
