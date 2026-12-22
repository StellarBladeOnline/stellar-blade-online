-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The first-launch guide's words (ui/kit/guide.lua) and its row on the SBO menu's Help tab (ui/kit/hub_help.lua),
-- kept apart from ui/text.lua.
-- G.en is English: nine pages, each a title and a body (\n starts a new line), then the rows, the page line and the
-- Help tab's row. Another language's table sits under the culture name ui/text.lua gives it (G.fr, G['zh-Hans']...),
-- with G.en's keys at every level and ui/text.lua's words for what the guide names: the menu's rows and values, Night
-- Operation (night.title) and the Doro race (race.title). Keys, console commands, file names and the Discord address
-- are inside the strings and stay as written in every language, but for Space, Ctrl, Shift and Enter where the
-- language's keyboard names them its own way, as ui/text.lua writes Strg, Maiusc and Invio. The game's language picks
-- the table (G.pick, as T.pick) unless ui_language=english; a language with no table, or a word missing from one (a
-- page included), reads English.
local G={}
G.en={
    pages={
        {title='Welcome to Stellar Blade Online',
         body='Stellar Blade Online (SBO) is a mod with two ways to play with others over Steam.\nCoop: your '
            .."friends' EVEs join your story on your coop save. The host decides the rules. A Coop session holds "
            .."up to 4 players for now.\nOnline: the title screen's Online entry signs you in to the SBO server. "
            ..'There the server decides every rule. Online is still in development.\nOpen this guide again at any '
            .."time from the SBO menu's Help tab (F5)."},
        {title='Coop sessions',
         body='Press F5 in the world to open the SBO menu on its Online tab. Hold F1, or D-pad Right on a '
            ..'controller, for the function wheel. On the Online tab, Host a session opens Create a session: pick Who can join '
            ..'and the session rules, then Start. Find a session lists the open sessions you can join.\nWith '
            ..'Invitation, send the 7-character code from Copy my code. A player who is not on your Steam friends '
            ..'list waits until you accept them.\nF6: status\nF8: leave the session\nEnter: chat (on a controller, hold LB and press D-pad Left, or pick '
            ..'Chat in the function wheel)\nAt a camp phone booth, F5 opens the coop line on the Online tab.'
            ..' On a controller: R2 opens the phone, R2 again opens the coop line.'},
        {title='Coop saves',
         body='Shared enemies, shared quests, Night Operation, Doro races and Leviathan run on coop saves. These '
            ..'are copies of your saves made by the mod. It never writes to your own save files and backs them up '
            ..'before the first copy.\nOn the title screen you pick coop (the copies) or solo (your own saves).'},
        {title='A shared world',
         body="On the same map, common enemies have one HP bar for both of you and die on both screens at once. They "
            .."stand in the same spot in both games and go after whoever hit them last. Bosses share their HP and "
            .."their phases.\nBy default a kill counts for you if you fought or stood within 30 m.\nWhile the host "
            .."watches a cutscene, the guest's game waits. Shared quests and revives by your friend are on by "
            .."default. Turn them off in the SBO menu's Settings tab."},
        {title='Night Operation',
         body='Night Operation is a wave survival mode that Shift Up cut before release. A run has five timed '
            ..'waves. When the host starts it during a session, you share the timer and the score. Points from a '
            ..'run buy items.\nType these in the console (F10 or ~) on a coop save:\nsbo nightop start: start a '
            ..'run\nsbo nightop shop: open the shop screen\n'
            ..'sbo nightop buy: list the items\nsbo nightop buy <n>: buy item n\nsbo challenge: graded '
            ..'challenges'},
        {title='Doro races',
         body='In a Doro race both EVEs turn into Doro. Record a track first, then race on it:\nsbo race record '
            ..'<name>: start recording\nF9: add a checkpoint where you stand\nsbo race save: save the track\nsbo '
            ..'race start <name>: start the race (coop save)\nThe race starts after a countdown. After GO, Doro '
            ..'handles like a car and speeds up over time. R2 or the B key drifts. Steering hard at speed drifts '
            ..'too. The ranking shows at the end.'},
        {title='Leviathan and the free camera',
         body='Leviathan is a Naytiba cut from the game. On a coop save, sbo leviathan show places it in front '
            ..'of you and starts a free camera for filming. sbo leviathan off removes both.\nW A S D or Z Q S D: '
            ..'fly\nSpace or E: up\nCtrl or C: down\nShift: faster\nMouse: look around'},
        {title='Settings',
         body="The Settings tab of the SBO menu sets the keys, the partner HUD, who can join, the coop saves, the "
            .."combat rules, the menu's size and its sounds. The values are stored in sbo-settings.txt.\nSet Menu "
            .."language to English to read the mod in English."},
        {title='Help',
         body='Ask questions or find a partner for online play on the Discord: discord.gg/tvFApEEVfj\nTo report a bug, close '
            ..'the game. Before you start it again, send sbo-report.txt, sbo-link.log and UE4SS.log.\nMother '
            ..'Sphere art by timediffer24.'},
    },
    -- The rows, the page line (the page's number, then how many) and the row on the SBO menu's Help tab.
    next='Next',back='Back',close='Close',never="Don't show again",page='Page %d of %d',row='Guide',
}
G.fr={
    pages={
        {title='Bienvenue dans Stellar Blade Online',
         body="Stellar Blade Online (SBO) est un mod qui offre deux façons de jouer avec d'autres via Steam.\nCoop "
            ..": les EVE de vos amis rejoignent votre histoire sur votre sauvegarde coop. L'hôte décide des "
            .."règles. Une session Coop accueille jusqu'à 4 joueurs pour l'instant.\nEn ligne : l'entrée En ligne "
            .."de l'écran titre vous connecte au serveur SBO. Là, le serveur décide de toutes les règles. Ce mode "
            .."est encore en développement.\nRouvrez ce guide à tout moment depuis l'onglet Aide du menu SBO (F5)."},
        {title='Sessions Coop',
         body='Dans le monde du jeu, appuyez sur F5 pour ouvrir le menu SBO sur son onglet En ligne. Maintenez F1, '
            ..'ou D-pad Right à la manette, pour la roue des fonctions. Sous l\'onglet En ligne, Héberger une session ouvre Créer une '
            ..'session : choisissez Qui peut rejoindre et les règles de la session, puis Lancer. Trouver une session '
            ..'liste les sessions ouvertes que vous pouvez rejoindre.\nAvec Sur invitation, envoyez le code de 7 '
            .."caractères donné par Copier mon code. Une personne absente de votre liste d'amis Steam attend que "
            .."vous l'acceptiez.\nF6 : état\nF8 : quitter la session\nEntrée : discussion (manette : LB + D-pad Left, ou la roue des fonctions)"
            .."\nPrès d'une cabine téléphonique de camp, F5 ouvre la ligne coop dans l'onglet En ligne."
            ..' À la manette : R2, puis R2 à nouveau.'},
        {title='Sauvegardes coop',
         body="Les ennemis partagés, les quêtes partagées, l'opération nocturne, les courses de Doro et Leviathan "
            ..'fonctionnent sur des sauvegardes coop. Ce sont des copies de vos sauvegardes faites par le mod. Il '
            .."n'écrit jamais dans vos propres fichiers de sauvegarde et en fait une copie de secours avant la "
            .."première conversion.\nÀ l'écran titre, vous choisissez le coop (les copies) ou le solo (vos propres "
            ..'sauvegardes).'},
        {title='Un monde partagé',
         body="Sur la même carte, les ennemis communs ont une seule barre de PV pour vous deux et meurent en même "
            .."temps sur les deux écrans. Ils se tiennent au même endroit dans les deux parties et attaquent celui "
            .."qui les a frappés en dernier. Les boss partagent leurs PV et leurs phases.\nPar défaut, un ennemi tué "
            .."compte pour vous si vous l'avez combattu ou si vous étiez à moins de 30 m.\nQuand l'hôte regarde une "
            .."cinématique, la partie de l'invité attend. Par défaut, les quêtes partagées sont actives et votre "
            .."partenaire peut vous relever. Les deux se règlent dans l'onglet Réglages du menu SBO."},
        {title='Opération nocturne',
         body="L'opération nocturne est un mode de survie par vagues que Shift Up a retiré avant la sortie. Une "
            .."opération compte cinq vagues chronométrées. Quand l'hôte la lance pendant une session, vous partagez "
            .."le chrono et le score. Les points d'une opération servent à acheter des objets.\nTapez ces commandes "
            ..'dans la console (F10 ou ~) sur une sauvegarde coop :\nsbo nightop start : lancer une '
            .."opération\nsbo nightop shop : ouvrir l'écran de la boutique\n"
            .."sbo nightop buy : lister les objets\nsbo nightop buy <n> : acheter l'objet n\nsbo "
            ..'challenge : défis notés'},
        {title='Courses de Doro',
         body="Dans une course de Doro, les deux EVE se changent en Doro. Enregistrez d'abord un circuit, puis "
            .."faites la course dessus :\nsbo race record <name> : lancer l'enregistrement\nF9 : poser un point de "
            ..'contrôle là où vous êtes\nsbo race save : enregistrer le circuit\nsbo race start <name> : lancer la '
            ..'course (sauvegarde coop)\nLa course part après un compte à rebours. Ensuite, Doro se conduit comme '
            ..'une voiture et prend de la vitesse avec le temps. R2 ou la touche B fait déraper. Braquer fort à '
            .."grande vitesse fait aussi déraper. Le classement s'affiche à la fin."},
        {title='Leviathan et la caméra libre',
         body='Leviathan est un Naytiba retiré du jeu. Sur une sauvegarde coop, sbo leviathan show le place devant '
            ..'vous et lance une caméra libre pour filmer. sbo leviathan off retire les deux.\nW A S D ou Z Q S D : '
            ..'voler\nSpace ou E : monter\nCtrl ou C : descendre\nMaj : plus vite\nSouris : regarder autour'},
        {title='Réglages',
         body="L'onglet Réglages du menu SBO règle les touches, l'affichage du partenaire, qui peut rejoindre, les "
            .."sauvegardes coop, les règles de combat, la taille du menu et ses sons. Les valeurs sont enregistrées "
            .."dans sbo-settings.txt.\nRéglez Langue du menu sur Anglais pour lire le mod en anglais."},
        {title='Aide',
         body='Posez vos questions ou trouvez un partenaire de jeu en ligne sur le Discord : discord.gg/tvFApEEVfj\nPour '
            ..'signaler un bug, fermez le jeu. Avant de le relancer, envoyez sbo-report.txt, sbo-link.log et '
            ..'UE4SS.log.\nIllustration de Mother Sphere par timediffer24.'},
    },
    next='Suivant',back='Retour',close='Fermer',never='Ne plus afficher',page='Page %d sur %d',row='Guide',
}
G.ar={
    pages={
        {title='مرحبًا بك في Stellar Blade Online',
         body='Stellar Blade Online (SBO) تعديل يتيح طريقتين للعب مع الآخرين عبر Steam.\nاللعب التعاوني: تنضم EVE '
            ..'أصدقائك إلى قصتك على ملف الحفظ التعاوني. المضيف هو من يقرر القواعد. تتسع جلسة اللعب التعاوني '
            ..'حاليًا لما يصل إلى 4 لاعبين.\nعبر الإنترنت: يسجّل خيار "عبر الإنترنت" في القائمة الرئيسية دخولك إلى '
            ..'خادم SBO. هناك يقرر الخادم كل القواعد. هذا الوضع ما زال قيد التطوير.\nيمكنك فتح هذا الدليل مجددًا '
            ..'في أي وقت من تبويب "المساعدة" في قائمة SBO (F5).'},
        {title='جلسات اللعب التعاوني',
         body='اضغط F5 في عالم اللعبة لفتح قائمة SBO على تبويب "أونلاين". اضغط مطولًا على F1، أو D-pad Right في يد '
            ..'التحكم، لفتح عجلة الوظائف. في تبويب "أونلاين"، يفتح "استضافة جلسة" "إنشاء جلسة": اختر "من يمكنه الانضمام" وقواعد '
            ..'الجلسة، ثم "بدء". ويعرض "البحث عن جلسة" الجلسات المفتوحة التي يمكنك الانضمام إليها.\nمع "بدعوة"، '
            ..'استخدم "نسخ رمز الانضمام" وأرسل الرمز المكوّن من 7 أحرف وأرقام. ومن ليس في قائمة أصدقائك على Steam '
            ..'ينتظر حتى تقبله.\nF6: الحالة\nF8: مغادرة الجلسة\nEnter: الدردشة (في يد التحكم، اضغط مطولًا على LB ثم اضغط D-pad Left، '
            ..'أو اختر "الدردشة" في عجلة الوظائف)\nعند كشك الهاتف في المخيم، يفتح F5 خط اللعب التعاوني في تبويب "أونلاين".'
            ..' بيد التحكم: يفتح R2 الهاتف، ثم يفتح R2 مرة أخرى خط اللعب التعاوني.'},
        {title='ملفات الحفظ التعاونية',
         body='تعمل مشاركة الأعداء ومشاركة المهام والتشغيل الليلي وسباقات دورو وLeviathan على ملفات الحفظ التعاونية. '
            ..'وهي نسخ من ملفات حفظك يصنعها التعديل. لا يكتب التعديل أبدًا في ملفات حفظك الأصلية، ويأخذ نسخة احتياطية '
            ..'منها قبل أول نسخ.\nفي القائمة الرئيسية تختار اللعب التعاوني (النسخ) أو اللعب منفردًا (ملفات حفظك '
            ..'الأصلية).'},
        {title='عالم مشترك',
         body='في الخريطة نفسها، يملك الأعداء العاديون شريط نقاط صحة واحدًا لكما معًا، ويموتون على الشاشتين في اللحظة '
            ..'نفسها. يقفون في الموضع نفسه في اللعبتين ويلاحقون آخر من ضربهم. ويتشارك الزعماء نقاط صحتهم ومراحلهم.\n'
            ..'افتراضيًا، يُحتسب العدو المهزوم لك إن قاتلته أو كنت ضمن 30 م.\nأثناء مشاهدة المضيف مشهدًا سينمائيًا، '
            ..'تنتظر لعبة الضيف. مشاركة المهام وإنعاش صديقك لك مفعّلان افتراضيًا. عطّلهما من تبويب "الإعدادات" في '
            ..'قائمة SBO.'},
        {title='التشغيل الليلي',
         body='التشغيل الليلي طور بقاء بالموجات حذفته Shift Up قبل الإصدار. يتكون كل تشغيل من خمس موجات محددة الوقت. '
            ..'عندما يبدأه المضيف أثناء جلسة، تتشاركان المؤقت والنقاط. وبنقاط التشغيل تشتري عناصر.\nاكتب هذه الأوامر '
            ..'في سطر الأوامر (F10 أو ~) على حفظ تعاوني:\nsbo nightop start: بدء تشغيل\n'
            ..'sbo nightop shop: فتح شاشة المتجر\n'
            ..'sbo nightop buy: عرض '
            ..'العناصر\nsbo nightop buy <n>: شراء العنصر n\nsbo challenge: تحديات بتقييم'},
        {title='سباقات دورو',
         body='في سباق دورو تتحول EVE لدى كل منكما إلى دورو. سجّل مسارًا أولًا، ثم تسابق عليه:\nsbo race record <name>: '
            ..'بدء التسجيل\nF9: إضافة نقطة تفتيش حيث تقف\nsbo race save: حفظ المسار\nsbo race start <name>: بدء '
            ..'السباق (حفظ تعاوني)\nيبدأ السباق بعد عد تنازلي. بعد "انطلق!" يُقاد دورو كالسيارة وتزداد سرعته مع الوقت. '
            ..'اضغط R2 أو المفتاح B للانجراف. والانعطاف بقوة في السرعة العالية يسبب الانجراف أيضًا. يظهر الترتيب في '
            ..'النهاية.'},
        {title='Leviathan والكاميرا الحرة',
         body='Leviathan هو Naytiba حُذف من اللعبة. على حفظ تعاوني، يضعه الأمر sbo leviathan show أمامك ويشغّل كاميرا '
            ..'حرة للتصوير. ويزيل الأمر sbo leviathan off الاثنين.\nW A S D أو Z Q S D: الطيران\nSpace أو E: '
            ..'صعود\nCtrl أو C: نزول\nShift: أسرع\nالفأرة: النظر حولك'},
        {title='الإعدادات',
         body='يضبط تبويب "الإعدادات" في قائمة SBO المفاتيح وواجهة الشريك ومن يمكنه الانضمام وملفات الحفظ التعاونية '
            ..'وقواعد القتال وحجم القائمة وأصواتها. تُخزَّن القيم في sbo-settings.txt.\nاضبط "لغة القائمة" على '
            ..'"English" لقراءة التعديل بالإنجليزية.'},
        {title='المساعدة',
         body='اطرح أسئلتك أو ابحث عن شريك للعب عبر الإنترنت على Discord: discord.gg/tvFApEEVfj\nللإبلاغ عن خطأ، أغلق اللعبة. '
            ..'وقبل تشغيلها مجددًا، أرسل sbo-report.txt وsbo-link.log وUE4SS.log.\nرسم Mother Sphere: timediffer24.'},
    },
    next='التالي',back='رجوع',close='إغلاق',never='عدم العرض مجددًا',page='الصفحة %d من %d',row='الدليل',
}
G.da={
    pages={
        {title='Velkommen til Stellar Blade Online',
         body='Stellar Blade Online (SBO) er en mod med to måder at spille med andre på via Steam.\nCoop: dine '
            ..'venners EVE kommer ind i din historie på dit gemte coop-spil. Værten bestemmer reglerne. En '
            ..'Coop-session har plads til op til 4 spillere indtil videre.\nOnline: punktet Online i hovedmenuen '
            ..'logger dig ind på SBO-serveren. Der bestemmer serveren alle regler. Online er stadig under '
            ..'udvikling.\nÅbn denne guide igen når som helst fra fanen Hjælp i SBO-menuen (F5).'},
        {title='Coop-sessioner',
         body='Tryk på F5 i spilverdenen for at åbne SBO-menuen på fanen Online. Hold F1, eller D-pad Right på en '
            ..'controller, nede for funktionshjulet. På fanen Online åbner Vær vært for en session Opret en session: vælg Hvem '
            ..'kan deltage og sessionsreglerne. Vælg derefter Start. Find en session viser de åbne sessioner, du kan '
            ..'deltage i.\nVed Invitation sender du koden på 7 tegn fra Kopiér min kode. En spiller, der ikke er på '
            ..'din Steam-venneliste, venter, til du accepterer vedkommende.\nF6: status\nF8: forlad '
            ..'sessionen\nEnter: chat (på en controller: hold LB nede og tryk på D-pad Left, eller vælg Chat i '
            ..'funktionshjulet)\nVed en lejrs telefonboks åbner F5 '
            ..'coop-linjen på fanen Online. På en controller: R2 åbner telefonen, R2 igen åbner coop-linjen.'},
        {title='Gemte coop-spil',
         body='Delte fjender, delte quests, Natmission, Doro-løb og Leviathan kører på gemte coop-spil. Det er '
            ..'kopier af dine gemte spil, som modden laver. Den skriver aldrig til dine egne gemte spil og tager en '
            ..'sikkerhedskopi af dem før den første kopi.\nI hovedmenuen vælger du coop (kopierne) eller solo (dine '
            ..'egne gemte spil).'},
        {title='En delt verden',
         body='I samme område har almindelige fjender én HP-bjælke for jer begge og dør på begge skærme på samme tid. '
            ..'De står samme sted i begge spil og går efter den, der ramte dem sidst. Bosser deler HP og faser.\nSom '
            ..'standard tæller et drab for dig, hvis du kæmpede eller stod inden for 30 m.\nMens værten ser en '
            ..'mellemsekvens, venter gæstens spil. Delte quests og genoplivning fra din ven er slået til som '
            ..'standard. Slå dem fra på fanen Indstillinger i SBO-menuen.'},
        {title='Natmission',
         body='Natmission er en overlevelsestilstand med bølger, som Shift Up fjernede før udgivelsen. En mission '
            ..'har fem bølger på tid. Når værten starter den under en session, deler I tiden og pointene. Pointene '
            ..'fra en mission bruges til at købe genstande.\nSkriv disse i konsollen (F10 eller ~) på et gemt '
            ..'coop-spil:\nsbo nightop start: start en mission\nsbo nightop shop: åbn butiksskærmen\n'
            ..'sbo nightop buy: vis genstandene\nsbo nightop '
            ..'buy <n>: køb genstand n\nsbo challenge: udfordringer med bedømmelse'},
        {title='Doro-løb',
         body='I et Doro-løb bliver begge spilleres EVE til Doro. Optag først en rute, og kør derefter løbet på '
            ..'den:\nsbo race record <name>: start optagelsen\nF9: sæt et checkpoint, hvor du står\nsbo race save: '
            ..'gem ruten\nsbo race start <name>: start løbet (gemt coop-spil)\nLøbet starter efter en nedtælling. '
            ..'Efter AF STED! styrer Doro som en bil og bliver hurtigere med tiden. R2 eller B-tasten får Doro til '
            ..'at drifte. Skarp styring i høj fart giver også drift. Placeringerne vises til sidst.'},
        {title='Leviathan og det frie kamera',
         body='Leviathan er en Naytiba, der blev fjernet fra spillet. På et gemt coop-spil placerer sbo leviathan '
            ..'show den foran dig og starter et frit kamera til optagelser. sbo leviathan off fjerner begge.\nW A S '
            ..'D eller Z Q S D: flyv\nSpace eller E: op\nCtrl eller C: ned\nShift: hurtigere\nMus: se dig omkring'},
        {title='Indstillinger',
         body="Fanen Indstillinger i SBO-menuen styrer tasterne, partner-HUD'en, hvem der kan deltage, de gemte "
            .."coop-spil, kampreglerne samt menuens størrelse og lyde. Værdierne gemmes i sbo-settings.txt.\nSæt "
            .."Menusprog til Engelsk for at læse modden på engelsk."},
        {title='Hjælp',
         body='Stil spørgsmål eller find en partner til onlinespil på Discord: discord.gg/tvFApEEVfj\nLuk spillet for at '
            ..'rapportere en fejl. Send sbo-report.txt, sbo-link.log og UE4SS.log, før du starter det '
            ..'igen.\nMother Sphere-illustrationen er af timediffer24.'},
    },
    next='Næste',back='Tilbage',close='Luk',never='Vis ikke igen',page='Side %d af %d',row='Guide',
}
G.de={
    pages={
        {title='Willkommen bei Stellar Blade Online',
         body='Stellar Blade Online (SBO) ist ein Mod mit zwei Arten, über Steam mit anderen zu spielen.\nKoop: '
            ..'Die EVEs deiner Freunde treten deiner Geschichte auf deinem Koop-Speicherstand bei. Der Host '
            ..'bestimmt die Regeln. Eine Koop-Sitzung fasst vorerst bis zu 4 Spieler.\nOnline: Der Eintrag Online '
            ..'im Hauptmenü meldet dich beim SBO-Server an. Dort bestimmt der Server alle Regeln. Online ist noch '
            ..'in Entwicklung.\nDiese Anleitung kannst du jederzeit im Tab „Hilfe“ des SBO-Menüs (F5) wieder '
            ..'öffnen.'},
        {title='Koop-Sitzungen',
         body='Drück in der Spielwelt F5, um das SBO-Menü auf seinem Tab „Online“ zu öffnen. Halte F1 oder am '
            ..'Controller D-pad Right für das Funktionsrad. Auf dem Tab „Online“ öffnet „Sitzung hosten“ „Sitzung erstellen“: Wähl '
            ..'„Wer darf beitreten“ und die Sitzungsregeln, dann „Starten“. „Sitzung finden“ listet die offenen '
            ..'Sitzungen, denen du beitreten kannst.\nBei „Einladung“ schickst du den 7-stelligen Code aus „Meinen '
            ..'Code kopieren“. Wer nicht auf deiner Steam-Freundesliste steht, wartet, bis du ihn annimmst.\nF6: '
            ..'Status\nF8: Sitzung verlassen\nEnter: Chat (am Controller LB halten und D-pad Left drücken oder im '
            ..'Funktionsrad „Chat“ wählen)\nAn der '
            ..'Telefonzelle eines Lagers öffnet F5 die Koop-Leitung im Tab „Online“.'
            ..' Am Controller: R2, dann noch einmal R2.'},
        {title='Koop-Speicherstände',
         body='Gemeinsame Gegner, gemeinsame Quests, der nächtliche Einsatz, Doro-Rennen und Leviathan brauchen '
            ..'Koop-Speicherstände. Das sind Kopien deiner Speicherstände, die der Mod anlegt. Er schreibt nie in '
            ..'deine eigenen Speicherdateien und sichert sie vor der ersten Kopie.\nIm Hauptmenü wählst du Koop (die '
            ..'Kopien) oder solo (deine eigenen Speicherstände).'},
        {title='Eine gemeinsame Welt',
         body='Im selben Gebiet haben normale Gegner eine LP-Leiste für euch beide und sterben auf beiden '
            ..'Bildschirmen gleichzeitig. Sie stehen in beiden Spielen an derselben Stelle und greifen den an, der '
            ..'sie zuletzt getroffen hat. Bosse teilen ihre LP und ihre Phasen.\nStandardmäßig zählt ein Kill für '
            ..'dich, wenn du mitgekämpft hast oder höchstens 30 m entfernt warst.\nWährend der Host eine '
            ..'Zwischensequenz sieht, wartet das Spiel des Gastes. Gemeinsame Quests und das Wiederbeleben durch den '
            ..'Partner sind standardmäßig an. Du schaltest sie im Tab „Einstellungen“ des SBO-Menüs aus.'},
        {title='Nächtlicher Einsatz',
         body='Der nächtliche Einsatz ist ein Überlebensmodus in Wellen, den Shift Up vor dem Release gestrichen '
            ..'hat. Ein Einsatz hat fünf Wellen mit Zeitlimit. Startet der Host ihn in einer Sitzung, teilt ihr Zeit '
            ..'und Punkte. Mit den Punkten aus Einsätzen kaufst du Gegenstände.\nGib in der Konsole (F10 oder ~) auf '
            ..'einem Koop-Speicherstand ein:\nsbo nightop start: Einsatz starten\n'
            ..'sbo nightop shop: Shop-Bildschirm öffnen\n'
            ..'sbo nightop buy: Gegenstände '
            ..'auflisten\nsbo nightop buy <n>: Gegenstand n kaufen\nsbo challenge: Herausforderungen mit '
            ..'Wertung'},
        {title='Doro-Rennen',
         body='In einem Doro-Rennen werden beide EVEs zu Doro. Zeichne zuerst eine Strecke auf und tritt dann darauf '
            ..'an:\nsbo race record <name>: Aufnahme starten\nF9: Checkpoint an deiner Position setzen\nsbo race '
            ..'save: Strecke speichern\nsbo race start <name>: Rennen starten (Koop-Speicherstand)\nDas Rennen '
            ..'beginnt nach einem Countdown. Ab LOS! steuert sich Doro wie ein Auto und wird mit der Zeit schneller. '
            ..'Mit R2 oder der Taste B driftest du. Scharfes Lenken bei hohem Tempo löst ebenfalls einen Drift aus. '
            ..'Am Ende erscheint die Rangliste.'},
        {title='Leviathan und die freie Kamera',
         body='Leviathan ist ein Naytiba, der aus dem Spiel gestrichen wurde. Auf einem Koop-Speicherstand stellt '
            ..'sbo leviathan show ihn vor dich und startet eine freie Kamera zum Filmen. sbo leviathan off '
            ..'entfernt beides.\nW A S D oder Z Q S D: fliegen\nLeertaste oder E: hoch\nStrg oder C: runter\nShift: '
            ..'schneller\nMaus: umsehen'},
        {title='Einstellungen',
         body='Im Tab „Einstellungen“ des SBO-Menüs stellst du die Tasten, das Partner-HUD, wer beitreten darf, die '
            ..'Koop-Speicherstände, die Kampfregeln sowie Größe und Töne des Menüs ein. Die Werte stehen in '
            ..'sbo-settings.txt.\nStell „Menüsprache“ auf „Englisch“, um den Mod auf Englisch zu lesen.'},
        {title='Hilfe',
         body='Stell Fragen oder finde einen Partner fürs Online-Spiel auf dem Discord: discord.gg/tvFApEEVfj\nUm einen Fehler zu '
            ..'melden, schließ das Spiel. Schick vor dem nächsten Start sbo-report.txt, sbo-link.log und '
            ..'UE4SS.log.\nBild der Mother Sphere von timediffer24.'},
    },
    next='Weiter',back='Zurück',close='Schließen',never='Nicht mehr anzeigen',page='Seite %d von %d',row='Anleitung',
}
G.es={
    pages={
        {title='Bienvenido a Stellar Blade Online',
         body='Stellar Blade Online (SBO) es un mod con dos formas de jugar con otros a través de Steam.\nCoop: '
            ..'las EVE de tus amigos se unen a tu historia en tu partida coop. El anfitrión decide las reglas. '
            ..'Por ahora, una sesión Coop admite hasta 4 jugadores.\nEn línea: la opción En línea del menú '
            ..'principal te conecta al servidor SBO. Allí el servidor decide todas las reglas. Este modo aún está '
            ..'en desarrollo.\nPuedes volver a abrir esta guía en cualquier momento desde la pestaña Ayuda del '
            ..'menú SBO (F5).'},
        {title='Sesiones Coop',
         body='Pulsa F5 en el mundo del juego para abrir el menú SBO en su pestaña En línea. Mantén F1, o D-pad '
            ..'Right en el mando, para la rueda de funciones. En la pestaña En línea, Crear una sesión abre una pantalla donde eliges '
            ..'Quién puede unirse y las reglas de la sesión; luego elige Empezar. Buscar una sesión muestra las '
            ..'sesiones abiertas a las que puedes unirte.\nCon Invitación, envía el código de 7 caracteres que da '
            ..'Copiar mi código. Quien no esté en tu lista de amigos de Steam espera a que lo aceptes.\nF6: '
            ..'estado\nF8: salir de la sesión\nIntro: chat (en el mando, mantén LB y pulsa D-pad Left, o elige Chat en la '
            ..'rueda de funciones)\nEn una cabina telefónica '
            ..'de campamento, F5 abre la línea coop en la pestaña En línea.'
            ..' Con mando: R2 abre el teléfono y R2 otra vez abre la línea coop.'},
        {title='Partidas coop',
         body='Los enemigos compartidos, las misiones compartidas, la operación nocturna, las carreras de Doro y '
            ..'Leviathan usan partidas coop. Son copias de tus partidas que crea el mod. Nunca escribe en tus '
            ..'propios archivos de guardado y hace una copia de seguridad de ellos antes de la primera '
            ..'conversión.\nEn el menú principal eliges coop (las copias) o solo (tus propias partidas).'},
        {title='Un mundo compartido',
         body='En el mismo mapa, los enemigos comunes tienen una sola barra de PS para los dos y mueren a la vez en '
            ..'ambas pantallas. Están en el mismo sitio en las dos partidas y atacan a quien los golpeó por última '
            ..'vez. Los jefes comparten sus PS y sus fases.\nPor defecto, una baja cuenta para ti si combatiste o '
            ..'estabas a menos de 30 m.\nMientras el anfitrión ve una cinemática, la partida del invitado espera. Por '
            ..'defecto, las misiones compartidas están activadas y tu compañero puede reanimarte. Ambas cosas se '
            ..'desactivan en la pestaña Ajustes del menú SBO.'},
        {title='Operación nocturna',
         body='La operación nocturna es un modo de supervivencia por oleadas que Shift Up eliminó antes del '
            ..'lanzamiento. Una operación tiene cinco oleadas con tiempo límite. Si el anfitrión la inicia durante '
            ..'una sesión, compartís el tiempo y la puntuación. Los puntos de una operación sirven para comprar '
            ..'objetos.\nEscribe esto en la consola (F10 o ~) en una partida coop:\nsbo nightop start: iniciar una '
            ..'operación\nsbo nightop shop: abrir la pantalla de la tienda\n'
            ..'sbo nightop buy: ver los objetos\nsbo nightop buy <n>: comprar el objeto n\nsbo '
            ..'challenge: desafíos con nota'},
        {title='Carreras de Doro',
         body='En una carrera de Doro, las dos EVE se convierten en Doro. Primero graba un circuito y luego corre en '
            ..'él:\nsbo race record <name>: empezar a grabar\nF9: poner un punto de control donde estás\nsbo race '
            ..'save: guardar el circuito\nsbo race start <name>: iniciar la carrera (partida coop)\nLa carrera '
            ..'empieza tras una cuenta atrás. Luego, Doro se conduce como un coche y acelera con el tiempo. R2 o la '
            ..'tecla B sirven para derrapar. Girar bruscamente a gran velocidad también hace derrapar. La '
            ..'clasificación aparece al final.'},
        {title='Leviathan y la cámara libre',
         body='Leviathan es un Naytiba eliminado del juego. En una partida coop, sbo leviathan show lo coloca '
            ..'delante de ti y activa una cámara libre para grabar. sbo leviathan off quita las dos cosas.\nW A S D '
            ..'o Z Q S D: volar\nSpace o E: subir\nCtrl o C: bajar\nMayús: más rápido\nRatón: mirar alrededor'},
        {title='Ajustes',
         body='La pestaña Ajustes del menú SBO ajusta las teclas, el HUD del compañero, quién puede unirse, las '
            ..'partidas coop, las reglas de combate, el tamaño del menú y sus sonidos. Los valores se guardan en '
            ..'sbo-settings.txt.\nPon Idioma del menú en Inglés para ver el mod en inglés.'},
        {title='Ayuda',
         body='Haz preguntas o busca compañero para jugar en línea en el Discord: discord.gg/tvFApEEVfj\nPara informar de un '
            ..'error, cierra el juego. Antes de volver a iniciarlo, envía sbo-report.txt, sbo-link.log y '
            ..'UE4SS.log.\nIlustración de Mother Sphere por timediffer24.'},
    },
    next='Siguiente',back='Atrás',close='Cerrar',never='No volver a mostrar',page='Página %d de %d',row='Guía',
}
G['es-MX']={
    pages={
        {title='Bienvenido a Stellar Blade Online',
         body='Stellar Blade Online (SBO) es un mod con dos formas de jugar con otros a través de Steam.\nCoop: '
            ..'las EVE de tus amigos se unen a tu historia en tu partida coop. El anfitrión decide las reglas. '
            ..'Por ahora, una sesión Coop admite hasta 4 jugadores.\nEn línea: la opción En línea del menú '
            ..'principal te conecta al servidor SBO. Ahí el servidor decide todas las reglas. Este modo todavía '
            ..'está en desarrollo.\nPuedes volver a abrir esta guía cuando quieras desde la pestaña Ayuda del menú '
            ..'SBO (F5).'},
        {title='Sesiones Coop',
         body='Presiona F5 en el mundo para abrir el menú SBO en su pestaña En línea. Mantén presionado F1, o D-pad '
            ..'Right en un control, para la rueda de funciones. En la pestaña En línea, Crear una sesión abre una pantalla donde eliges '
            ..'Quién puede unirse y las reglas de la sesión; después elige Comenzar. Buscar una sesión muestra las '
            ..'sesiones abiertas a las que puedes unirte.\nCon Invitación, usa Copiar mi código y envía el código de '
            ..'7 caracteres. Quien no esté en tu lista de amigos de Steam espera a que aceptes la solicitud.\nF6: '
            ..'estado\nF8: salir de la sesión\nEnter: chat (en un control, LB + D-pad Left o la rueda de funciones)'
            ..'\nEn la cabina telefónica '
            ..'de un campamento, F5 abre la línea coop en la pestaña En línea.'
            ..' Con control: R2 y luego R2 otra vez.'},
        {title='Partidas coop',
         body='Los enemigos compartidos, las misiones compartidas, la operación nocturna, las carreras de Doro y '
            ..'Leviathan funcionan con partidas coop. Son copias de tus partidas guardadas que hace el mod. El mod '
            ..'nunca escribe en tus propios archivos de guardado y los respalda antes de la primera copia.\nEn el menú '
            ..'principal eliges jugar en coop (las copias) o en solitario (tus propias partidas).'},
        {title='Un mundo compartido',
         body='En el mismo mapa, los enemigos comunes tienen una sola barra de salud para los dos y mueren en ambas '
            ..'pantallas a la vez. Están en el mismo lugar en ambas partidas y van tras quien los golpeó por última '
            ..'vez. Los jefes comparten su salud y sus fases.\nDe forma predeterminada, un enemigo derrotado cuenta '
            ..'para ti si lo combatiste o estabas a menos de 30 m.\nMientras el anfitrión ve una cinemática, la '
            ..'partida del invitado espera. Las misiones compartidas y la reanimación por tu amigo están activadas de '
            ..'forma predeterminada. Desactívalas en la pestaña Configuración del menú SBO.'},
        {title='Operación nocturna',
         body='La operación nocturna es un modo de supervivencia por oleadas que Shift Up quitó antes del lanzamiento. '
            ..'Cada operación tiene cinco oleadas con tiempo límite. Si el anfitrión la inicia durante una sesión, '
            ..'comparten el tiempo y los puntos. Con los puntos de una operación compras objetos.\nEscribe esto en la '
            ..'consola (F10 o ~) con una partida coop:\nsbo nightop start: iniciar una operación\n'
            ..'sbo nightop shop: abrir la pantalla de la tienda\n'
            ..'sbo nightop buy: '
            ..'ver los objetos\nsbo nightop buy <n>: comprar el objeto n\nsbo challenge: desafíos con '
            ..'calificación'},
        {title='Carreras de Doro',
         body='En una carrera de Doro, las dos EVE se convierten en Doro. Primero graba un circuito y luego compite en '
            ..'él:\nsbo race record <name>: empezar a grabar\nF9: poner un punto de control donde estás\nsbo race '
            ..'save: guardar el circuito\nsbo race start <name>: iniciar la carrera (partida coop)\nLa carrera '
            ..'empieza tras una cuenta regresiva. Después de ¡ARRANCA!, Doro se maneja como un auto y acelera con el '
            ..'tiempo. Con R2 o la tecla B derrapas. Girar fuerte a alta velocidad también te hace derrapar. Al final '
            ..'se muestra la clasificación.'},
        {title='Leviathan y la cámara libre',
         body='Leviathan es un Naytiba que se quitó del juego. En una partida coop, sbo leviathan show lo coloca '
            ..'frente a ti y activa una cámara libre para grabar. sbo leviathan off quita ambos.\nW A S D o Z Q S D: '
            ..'volar\nSpace o E: subir\nCtrl o C: bajar\nShift: más rápido\nMouse: mirar alrededor'},
        {title='Configuración',
         body='La pestaña Configuración del menú SBO ajusta las teclas, el HUD del compañero, quién puede unirse, las '
            ..'partidas coop, las reglas de combate, y el tamaño y los sonidos del menú. Los valores se guardan en '
            ..'sbo-settings.txt.\nPon Idioma del menú en Inglés para leer el mod en inglés.'},
        {title='Ayuda',
         body='Haz preguntas o busca un compañero para jugar en línea en el Discord: discord.gg/tvFApEEVfj\nPara reportar un '
            ..'error, cierra el juego. Antes de volver a iniciarlo, envía sbo-report.txt, sbo-link.log y '
            ..'UE4SS.log.\nArte de Mother Sphere por timediffer24.'},
    },
    next='Siguiente',back='Atrás',close='Cerrar',never='No volver a mostrar',page='Página %d de %d',row='Guía',
}
G.fi={
    pages={
        {title='Tervetuloa Stellar Blade Onlineen',
         body='Stellar Blade Online (SBO) on modi, jolla voit pelata muiden kanssa Steamin kautta kahdella '
            ..'tavalla.\nCoop: kavereidesi EVEt liittyvät tarinaasi coop-tallennuksellasi. Isäntä päättää säännöt. '
            ..'Coop-istuntoon mahtuu toistaiseksi enintään 4 pelaajaa.\nVerkkopeli: päävalikon Verkkopeli-kohta '
            ..'kirjaa sinut SBO-palvelimelle. Siellä palvelin päättää kaikki säännöt. Verkkopeli on vielä '
            ..'kehitteillä.\nVoit avata tämän oppaan milloin tahansa uudelleen SBO-valikon Ohje-välilehdeltä (F5).'},
        {title='Coop-istunnot',
         body='Avaa SBO-valikko sen Online-välilehdelle painamalla pelimaailmassa F5. Pidä F1 pohjassa, tai '
            ..'ohjaimella D-pad Right, niin toimintoympyrä avautuu. Online-välilehdellä Isännöi istuntoa avaa näkymän Luo '
            ..'istunto: valitse Kuka voi liittyä ja istunnon säännöt, sitten Aloita. Etsi istunto näyttää avoimet '
            ..'istunnot, joihin voit liittyä.\nKun valintana on Kutsu, lähetä 7-merkkinen koodi kohdasta Kopioi '
            ..'koodini. Pelaaja, joka ei ole Steam-kaverilistallasi, odottaa, kunnes hyväksyt hänet.\nF6: tila\nF8: '
            ..'poistu istunnosta\nEnter: keskustelu (ohjaimella pidä LB pohjassa ja paina D-pad Left, tai '
            ..'valitse Keskustelu toimintoympyrästä)\nLeirin puhelinkopilla F5 avaa '
            ..'coop-linjan Online-välilehdelle. Ohjaimella: R2 avaa puhelimen, R2 uudelleen avaa coop-linjan.'},
        {title='Coop-tallennukset',
         body='Jaetut viholliset, jaetut tehtävät, Yöoperaatio, Doro-kilvat ja Leviathan toimivat '
            ..'coop-tallennuksilla. Ne ovat modin tekemiä kopioita tallennuksistasi. Modi ei koskaan kirjoita omiin '
            ..'tallennuksiisi ja varmuuskopioi ne ennen ensimmäistä kopiota.\nPäävalikossa valitset coopin (kopiot) '
            ..'tai yksinpelin (omat tallennuksesi).'},
        {title='Jaettu maailma',
         body='Samalla kartalla tavallisilla vihollisilla on teille yksi yhteinen HP-palkki, ja ne kuolevat '
            ..'kummallakin ruudulla yhtä aikaa. Ne seisovat samassa paikassa kummassakin pelissä ja käyvät sen '
            ..'kimppuun, joka osui niihin viimeksi. Pomot jakavat HP:nsa ja vaiheensa.\nOletuksena tappo lasketaan '
            ..'sinulle, jos taistelit tai olit alle 30 m:n päässä.\nKun isäntä katsoo välianimaatiota, vieraan peli '
            ..'odottaa. Jaetut tehtävät ja kumppanin elvytykset ovat oletuksena päällä. Poista ne käytöstä '
            ..'SBO-valikon Asetukset-välilehdellä.'},
        {title='Yöoperaatio',
         body='Yöoperaatio on aaltoihin perustuva selviytymistila, jonka Shift Up poisti ennen julkaisua. '
            ..'Operaatiossa on viisi ajastettua aaltoa. Kun isäntä aloittaa sen istunnon aikana, jaatte ajastimen ja '
            ..'pisteet. Operaatioiden pisteillä ostetaan tavaroita.\nKirjoita nämä konsoliin (F10 tai ~) '
            ..'coop-tallennuksella:\nsbo nightop start: aloita operaatio\nsbo nightop shop: avaa kaupan näkymä\n'
            ..'sbo nightop buy: näytä tavarat\nsbo '
            ..'nightop buy <n>: osta tavara n\nsbo challenge: arvosteltuja haasteita'},
        {title='Doro-kilvat',
         body='Doro-kilvassa kummankin pelaajan EVE muuttuu Doroksi. Tallenna ensin rata ja kilpaile sitten '
            ..'sillä:\nsbo race record <name>: aloita tallennus\nF9: lisää rastipiste kohtaan, jossa seisot\nsbo '
            ..'race save: tallenna rata\nsbo race start <name>: aloita kilpa (coop-tallennus)\nKilpa alkaa '
            ..'lähtölaskennan jälkeen. MENE!-merkin jälkeen Doro ohjautuu kuin auto ja kiihtyy ajan myötä. R2 tai '
            ..'B-näppäin saa Doron driftaamaan. Jyrkkä ohjaus kovassa vauhdissa saa sen myös driftaamaan. '
            ..'Sijoitukset näkyvät lopussa.'},
        {title='Leviathan ja vapaa kamera',
         body='Leviathan on pelistä poistettu Naytiba. Coop-tallennuksella sbo leviathan show tuo sen eteesi ja '
            ..'käynnistää vapaan kameran kuvaamista varten. sbo leviathan off poistaa molemmat.\nW A S D tai Z Q S '
            ..'D: lennä\nSpace tai E: ylös\nCtrl tai C: alas\nShift: nopeammin\nHiiri: katsele ympärillesi'},
        {title='Asetukset',
         body='SBO-valikon Asetukset-välilehdellä säädetään näppäimet, kumppanin HUD, kuka voi liittyä, '
            ..'coop-tallennukset, taistelusäännöt sekä valikon koko ja äänet. Arvot tallentuvat tiedostoon '
            ..'sbo-settings.txt.\nValitse kohtaan Valikon kieli arvo Englanti, niin modi näkyy englanniksi.'},
        {title='Ohje',
         body='Kysy kysymyksiä tai etsi kumppani verkkopeliin Discordista: discord.gg/tvFApEEVfj\nIlmoita virheestä '
            ..'sulkemalla ensin peli. Lähetä sbo-report.txt, sbo-link.log ja UE4SS.log ennen kuin käynnistät sen '
            ..'uudelleen.\nMother Sphere -kuvitus: timediffer24.'},
    },
    next='Seuraava',back='Takaisin',close='Sulje',never='Älä näytä uudelleen',page='Sivu %d/%d',row='Opas',
}
G.it={
    pages={
        {title='Benvenuti in Stellar Blade Online',
         body='Stellar Blade Online (SBO) è una mod con due modi per giocare con altri tramite Steam.\nCoop: le '
            .."EVE dei tuoi amici entrano nella tua storia sul tuo salvataggio coop. L'host decide le regole. Per "
            ..'ora una sessione Coop ospita fino a 4 giocatori.\nOnline: la voce Online del menu principale ti '
            ..'collega al server SBO. Lì il server decide tutte le regole. La modalità online è ancora in '
            ..'sviluppo.\nPuoi riaprire questa guida in qualsiasi momento dalla scheda «Aiuto» del menu SBO (F5).'},
        {title='Sessioni Coop',
         body='Nel mondo di gioco premi F5 per aprire il menu SBO sulla scheda «Online». Tieni premuto F1, o D-pad '
            ..'Right sul controller, per la ruota delle funzioni. Nella scheda «Online», «Ospita una sessione» apre «Crea una '
            ..'sessione»: scegli «Chi può unirsi» e le regole della sessione, poi «Avvia». «Trova una sessione» '
            ..'elenca le sessioni aperte a cui puoi unirti.\nCon «Invito», invia il codice di 7 caratteri preso con '
            ..'«Copia il mio codice». Chi non è tra i tuoi amici di Steam aspetta che tu lo accetti.\nF6: stato\nF8: '
            ..'lascia la sessione\nInvio: chat (sul controller tieni premuto LB e premi D-pad Left, oppure '
            ..'scegli «Chat» nella ruota delle funzioni)\nVicino alla cabina telefonica di '
            ..'un accampamento, F5 apre la linea coop nella scheda «Online».'
            ..' Con il controller: R2 apre il telefono, R2 di nuovo apre la linea coop.'},
        {title='Salvataggi coop',
         body="Nemici condivisi, missioni condivise, l'operazione notturna, gare di Doro e Leviathan richiedono i "
            ..'salvataggi coop. Sono copie dei tuoi salvataggi create dalla mod. La mod non scrive mai sui tuoi '
            ..'file di salvataggio e ne fa un backup prima della prima copia.\nNel menu principale scegli coop (le '
            ..'copie) o da solo (i tuoi salvataggi).'},
        {title='Un mondo condiviso',
         body="Sulla stessa mappa i nemici comuni hanno una sola barra dei PS per entrambi e muoiono su tutti e due "
            .."gli schermi nello stesso istante. Stanno nello stesso punto in entrambe le partite e attaccano chi li "
            .."ha colpiti per ultimo. I boss condividono PS e fasi.\nPer impostazione predefinita, un'uccisione conta "
            .."per te se hai combattuto o eri entro 30 m.\nMentre l'host guarda un filmato, la partita di chi si è "
            .."unito resta in attesa. Missioni condivise e rianimazione da parte dell'amico sono attive per "
            .."impostazione predefinita. Disattivale nella scheda «Impostazioni» del menu SBO."},
        {title='Operazione notturna',
         body="L'operazione notturna è una modalità di sopravvivenza a ondate che Shift Up ha tagliato prima "
            .."dell'uscita. Un'operazione ha cinque ondate a tempo. Se l'host la avvia durante una sessione, "
            ..'condividete timer e punteggio. Con i punti delle operazioni compri oggetti.\nScrivi nella console '
            .."(F10 o ~) su un salvataggio coop:\nsbo nightop start: avvia un'operazione\n"
            .."sbo nightop shop: apri la schermata del negozio\n"
            .."sbo nightop buy: "
            .."elenca gli oggetti\nsbo nightop buy <n>: compra l'oggetto n\nsbo challenge: sfide con "
            ..'valutazione'},
        {title='Gare di Doro',
         body='In una gara di Doro entrambe le EVE diventano Doro. Prima registra un percorso, poi gareggiaci '
            ..'sopra:\nsbo race record <name>: avvia la registrazione\nF9: piazza un checkpoint dove ti trovi\nsbo '
            ..'race save: salva il percorso\nsbo race start <name>: avvia la gara (salvataggio coop)\nLa gara '
            .."parte dopo un conto alla rovescia. Dopo il VIA!, Doro si guida come un'auto e accelera col tempo. R2 "
            ..'o il tasto B fanno derapare. Anche sterzare forte ad alta velocità fa derapare. Alla fine compare la '
            ..'classifica.'},
        {title='Leviathan e la telecamera libera',
         body='Leviathan è un Naytiba tagliato dal gioco. Su un salvataggio coop, sbo leviathan show lo piazza '
            ..'davanti a te e avvia una telecamera libera per le riprese. sbo leviathan off li rimuove entrambi.\nW '
            ..'A S D o Z Q S D: vola\nSpazio o E: su\nCtrl o C: giù\nMaiusc: più veloce\nMouse: guardati intorno'},
        {title='Impostazioni',
         body="La scheda «Impostazioni» del menu SBO imposta i tasti, l'HUD del partner, chi può unirsi, i salvataggi "
            .."coop, le regole di combattimento, la dimensione e i suoni del menu. I valori sono salvati in "
            .."sbo-settings.txt.\nImposta «Lingua del menu» su «Inglese» per leggere la mod in inglese."},
        {title='Aiuto',
         body='Fai domande o trova un partner per il gioco online sul Discord: discord.gg/tvFApEEVfj\nPer segnalare un bug, '
            ..'chiudi il gioco. Prima di riavviarlo, invia sbo-report.txt, sbo-link.log e '
            ..'UE4SS.log.\nIllustrazione della Mother Sphere di timediffer24.'},
    },
    next='Avanti',back='Indietro',close='Chiudi',never='Non mostrare più',page='Pagina %d di %d',row='Guida',
}
G.ja={
    pages={
        {title='Stellar Blade Onlineへようこそ',
         body='Stellar Blade Online（SBO）は、Steam経由でほかのプレイヤーと遊べ'
            ..'るMODです。\n協力プレイ：フレンドのEVEが、あなたの協力プレイ用セーブであなたの物語に参加します。ルー'
            ..'ルはホストが決めます。現在、協力プレイの1セッションの人数は最大4人です。\nオンライン：メインメニュー'
            ..'の「オンライン」からSBOサーバーにログインします。そこではルールをすべてサーバーが決めます。オンライ'
            ..'ンはまだ開発中です。\nこのガイドはSBOメニューの「ヘルプ」タブ（F5）からいつでも開けます。'},
        {title='協力プレイのセッション',
         body='ゲームプレイ中にF5を押すと、SBOメニューが「オンライン」タブで開きます。F1を長押しするか、コントローラーではD-pad Rightを長押しすると、ファンクションホイールが開きます。「オンライン」タブで「セッション'
            ..'をホスト」を選ぶと「セッションを作成」が開きます。「参加できる人」とセッションのルールを選び、「開始」を選んでください。「セッションを探す」には参加できるセッションが表示されます。\n「招待」の場合は、「'
            ..'自分のコードをコピー」で7文字のコードを相手に送ります。Steamのフレンドでない人は、あなたが承認するまで待ちます。\nF6：状態\nF8：セッションから退出\nEnter：チャット'
            ..'（コントローラーではLBを押しながらD-pad Leftを押すか、ファンクションホイールの「チャット」を選択）'
            ..'\nキャンプの電話ボックスでは、F5で「オンライン」タブの協力プレイ回線が開きます。'
            ..'コントローラーではR2を2回押します。'},
        {title='協力プレイ用セーブ',
         body='敵の共有、クエスト共有、夜間オペレーション、ドロレース、Leviathanは協力プレイ用セーブで動きます。'
            ..'協力プレイ用セーブは、MODが作るセーブデータのコピーです。MODは元のセーブデータに書き込まず、'
            ..'最初の変換の前にバックアップを作ります。\nメインメニューで、協力プレイ（コピー）'
            ..'かソロ（元のセーブデータ）を選びます。'},
        {title='世界の共有',
         body='同じマップでは、通常の敵のHPバーが2人で1本になり、両方の画面で同時に倒れます。敵は両方のゲームで同じ位置に立ち、最後に攻撃した人を狙います。ボスもHPとフェーズを共有します。\n'
            ..'初期設定では、交戦したか30m以内にいた場合、あなたの撃破としてカウントされます。\n'
            ..'ホストがイベントシーンを見ている間、ゲストのゲームは待機します。クエスト共有とパートナーによる蘇生は初期設定でオンです。SBOメニューの「設定」タブでオフにできます。'},
        {title='夜間オペレーション',
         body='夜間オペレーションは、Shift Upが発売前にカットしたウェーブ制のサバイバルモードです。'
            ..'1回のオペレーションは、制限時間付きの5ウェーブです。セッション中にホストが開始すると、'
            ..'タイマーとスコアを共有します。オペレーションで得たポイントでアイテムを買えます。'
            ..'\n協力プレイ用セーブで、コンソール（F10か~）に次のコマンドを入力します：\nsbo nightop start：'
            ..'オペレーションを開始\nsbo nightop shop：ショップ画面を開く\nsbo nightop buy：アイテム一覧\nsbo nightop buy <n>：アイテムnを購入\nsbo '
            ..'challenge：評価付きのチャレンジ'},
        {title='ドロレース',
         body='ドロレースでは、2人のEVEがドロに変身します。まずコースを記録し、そのコースでレースします：\nsbo race '
            ..'record <name>：記録を開始\nF9：今いる場所にチェックポイントを設置\nsbo race save：コースを保存\nsbo '
            ..'race start <name>：レースを開始（協力プレイ用セーブ）\nカウントダウンのあとにレースが始まります。'
            ..'GO!のあと、ドロは車のように走り、時間とともに加速します。R2かBキーでドリフトします。'
            ..'高速で大きくハンドルを切ってもドリフトします。最後に順位が表示されます。'},
        {title='Leviathanとフリーカメラ',
         body='LeviathanはゲームからカットされたNaytibaです。協力プレイ用セーブでsbo leviathan showを入力すると、'
            ..'目の前にLeviathanが現れ、撮影用のフリーカメラが始まります。sbo leviathan offで両方を消します。\nW A '
            ..'S DかZ Q S D：飛行\nSpaceかE：上昇\nCtrlかC：下降\nShift：高速\nマウス：視点移動'},
        {title='設定',
         body='SBOメニューの「設定」タブでは、キー、パートナー表示、参加できる人、協力プレイ用セーブ、戦闘ルール、メニューのサイズと効果音を設定します。設定値はsbo-settings.txtに保存されます。\n'
            ..'「メニューの言語」を「English」にすると、MODが英語で表示されます。'},
        {title='ヘルプ',
         body='質問やオンラインプレイの相手探しはDiscordへ：discord.gg/tvFApEEVfj\nバグを報告するときは、'
            ..'ゲームを終了してください。再び起動する前に、sbo-report.txt、sbo-link.log、'
            ..'UE4SS.logを送ってください。\nMother Sphereのイラスト：timediffer24'},
    },
    next='次へ',back='戻る',close='閉じる',never='今後は表示しない',page='ページ %d/%d',row='ガイド',
}
G.ko={
    pages={
        {title='Stellar Blade Online에 어서 오세요',
         body='Stellar Blade Online(SBO)은 Steam을 통해 다른 플레이어와 함께 플레이하는 모드입니다.\n코옵: 친구의 '
            ..'EVE가 내 코옵 세이브에서 내 이야기에 참가합니다. 규칙은 호스트가 정합니다. 현재 코옵 세션 하나에 '
            .."4명까지 플레이할 수 있습니다.\n온라인: 메인 화면의 '온라인' 항목으로 SBO 서버에 로그인합니다. "
            ..'그곳의 모든 규칙은 서버가 정합니다. 온라인은 아직 개발 중입니다.\n이 가이드는 언제든 SBO 메뉴의 '
            .."'도움말' 탭(F5)에서 다시 열 수 있습니다."},
        {title='코옵 세션',
         body="월드에서 F5를 누르면 SBO 메뉴가 '온라인' 탭으로 열립니다. F1을 길게 누르거나 컨트롤러는 D-pad Right를 길게 누르면 기능 휠이 열립니다. '온라인' 탭에서 '세션 열기'는 "
            .."'세션 만들기'를 엽니다. '참가 가능 대상'과 세션 규칙을 고른 뒤 '시작'을 누르세요. '세션 찾기'에는 참가할 수 있는 세션이 표시됩니다.\n'초대'로 설정했다면 '내 코드 "
            .."복사'로 7자리 코드를 복사해 보내세요. Steam 친구가 아닌 사람은 수락할 때까지 기다립니다.\nF6: 상태\nF8: 세션 나가기\nEnter: 채팅"
            .." (컨트롤러는 LB를 누른 채 D-pad Left를 누르거나 기능 휠에서 '채팅' 선택)"
            .."\n캠프의 공중전화에서는 F5가 '온라인' 탭의 코옵 회선을 엽니다."
            ..' 컨트롤러에서는 R2로 전화를 열고, R2를 한 번 더 누르면 코옵 회선이 열립니다.'},
        {title='코옵 세이브',
         body='적 공유, 퀘스트 공유, 야간 작전, 도로 레이스, Leviathan은 코옵 세이브에서 작동합니다. 코옵 세이브는 '
            ..'모드가 만든 세이브 사본입니다. 모드는 원래 세이브 파일에 절대 쓰지 않으며, 첫 사본을 만들기 전에 원래 '
            ..'세이브를 백업합니다.\n메인 화면에서 코옵 플레이(사본) 또는 혼자 플레이(원래 세이브)를 고릅니다.'},
        {title='공유되는 세계',
         body="같은 맵에서는 일반 적의 생명력 바 하나를 두 사람이 공유하고, 적은 두 화면에서 동시에 처치됩니다. 적은 두 게임에서 같은 위치에 있고, 마지막으로 공격한 사람을 노립니다. 보스는 "
            .."생명력과 페이즈를 공유합니다.\n기본 설정에서는 교전했거나 30m 이내에 있었다면 처치 보상을 받습니다.\n호스트가 컷신을 보는 동안 게스트의 게임은 대기합니다. 퀘스트 공유와 친구의 "
            .."부활은 기본적으로 켜져 있습니다. SBO 메뉴의 '설정' 탭에서 끄세요."},
        {title='야간 작전',
         body='야간 작전은 Shift Up이 출시 전에 삭제한 웨이브 생존 모드입니다. 한 번의 작전은 제한 시간이 있는 웨이브 '
            ..'5개로 이루어집니다. 세션 중에 호스트가 시작하면 타이머와 점수를 공유합니다. 작전에서 얻은 포인트로 '
            ..'아이템을 삽니다.\n코옵 세이브에서 콘솔(F10 또는 ~)에 다음을 입력하세요:\nsbo nightop start: 작전 '
            ..'시작\nsbo nightop shop: 상점 화면 열기\n'
            ..'sbo nightop buy: 아이템 목록\nsbo nightop buy <n>: n번 아이템 구매\nsbo challenge: 등급이 '
            ..'매겨지는 도전'},
        {title='도로 레이스',
         body="도로 레이스에서는 두 EVE가 모두 도로로 변합니다. 먼저 코스를 기록한 뒤 그 코스에서 레이스하세요:\nsbo "
            .."race record <name>: 기록 시작\nF9: 서 있는 곳에 체크포인트 추가\nsbo race save: 코스 저장\nsbo race "
            .."start <name>: 레이스 시작(코옵 세이브)\n카운트다운이 끝나면 레이스가 시작됩니다. '출발!' 이후 도로는 "
            .."자동차처럼 움직이고 시간이 지날수록 빨라집니다. R2 또는 B 키로 드리프트합니다. 빠른 속도에서 크게 "
            .."꺾어도 드리프트합니다. 마지막에 순위가 표시됩니다."},
        {title='Leviathan과 자유 카메라',
         body='Leviathan은 게임에서 삭제된 Naytiba입니다. 코옵 세이브에서 sbo leviathan show를 입력하면 눈앞에 '
            ..'Leviathan이 나타나고 촬영용 자유 카메라가 켜집니다. sbo leviathan off는 둘 다 없앱니다.\nW A S D 또는 '
            ..'Z Q S D: 비행\nSpace 또는 E: 위로\nCtrl 또는 C: 아래로\nShift: 빠르게\n마우스: 둘러보기'},
        {title='설정',
         body="SBO 메뉴의 '설정' 탭에서 키, 파트너 HUD, 참가 가능 대상, 코옵 세이브, 전투 규칙, 메뉴 크기와 효과음을 설정합니다. 설정값은 sbo-settings.txt에 "
            .."저장됩니다.\n모드를 영어로 보려면 '메뉴 언어'를 'English'로 설정하세요."},
        {title='도움말',
         body='Discord에서 질문하거나 온라인 플레이 파트너를 찾을 수 있습니다: discord.gg/tvFApEEVfj\n버그를 제보하려면 게임을 '
            ..'종료하세요. 게임을 다시 시작하기 전에 sbo-report.txt, sbo-link.log, UE4SS.log를 보내 주세요.\nMother '
            ..'Sphere 아트: timediffer24.'},
    },
    next='다음',back='뒤로',close='닫기',never='다시 보지 않기',page='페이지 %d/%d',row='가이드',
}
G.nl={
    pages={
        {title='Welkom bij Stellar Blade Online',
         body='Stellar Blade Online (SBO) is een mod met twee manieren om via Steam met anderen te spelen.\nCoop: '
            .."de EVE's van je vrienden komen in jouw verhaal op je opgeslagen coopgame. De host bepaalt de "
            ..'regels. Een Coop-sessie heeft voorlopig plaats voor maximaal 4 spelers.\nOnline: het item Online in '
            ..'het hoofdmenu meldt je aan bij de SBO-server. Daar bepaalt de server alle regels. Online is nog in '
            ..'ontwikkeling.\nJe kunt deze gids altijd opnieuw openen via het tabblad Hulp van het SBO-menu (F5).'},
        {title='Coop-sessies',
         body='Druk in de gamewereld op F5 om het SBO-menu op het tabblad Online te openen. Houd F1, of D-pad Right '
            ..'op een controller, ingedrukt voor het functiewiel. Op het tabblad Online opent Een sessie hosten Een sessie maken: '
            ..'kies Wie mag meedoen en de sessieregels, daarna Starten. Een sessie zoeken toont de open sessies '
            ..'waaraan je kunt meedoen.\nBij Uitnodiging stuur je de code van 7 tekens uit Mijn code kopiëren. Wie '
            ..'niet in je Steam-vriendenlijst staat, wacht tot je die speler accepteert.\nF6: status\nF8: sessie '
            ..'verlaten\nEnter: chat (houd op een controller LB ingedrukt en druk op D-pad Left, of kies Chat '
            ..'in het functiewiel)\nBij een telefooncel in een kamp opent F5 '
            ..'de cooplijn op het tabblad Online. Op een controller: R2 opent de telefoon, R2 nogmaals opent de '
            ..'cooplijn.'},
        {title='Opgeslagen coopgames',
         body='Gedeelde vijanden, gedeelde quests, de nachtelijke missie, Dororaces en Leviathan werken op '
            ..'opgeslagen coopgames. Dat zijn kopieën van je opgeslagen games die de mod maakt. De mod schrijft '
            ..'nooit naar je eigen opgeslagen games en maakt er een back-up van vóór de eerste kopie.\nIn het '
            ..'hoofdmenu kies je coop (de kopieën) of solo (je eigen opgeslagen games).'},
        {title='Een gedeelde wereld',
         body='In hetzelfde gebied hebben gewone vijanden één HP-balk voor jullie allebei en sterven ze tegelijk op '
            ..'beide schermen. Ze staan in beide games op dezelfde plek en gaan achter degene aan die ze het laatst '
            ..'raakte. Bazen delen hun HP en hun fases.\nStandaard telt een verslagen vijand voor jou als je meevocht '
            ..'of binnen 30 m stond.\nTerwijl de host een tussenfilmpje kijkt, wacht de game van de gast. Gedeelde '
            ..'quests en reanimeren door je vriend staan standaard aan. Zet ze uit op het tabblad Instellingen van '
            ..'het SBO-menu.'},
        {title='Nachtelijke missie',
         body='De nachtelijke missie is een survivalmodus met golven die Shift Up vóór de release heeft geschrapt. '
            ..'Een missie heeft vijf golven op tijd. Als de host er een start tijdens een sessie, delen jullie de '
            ..'timer en de score. Met de punten uit een missie koop je items.\nTyp deze in de console (F10 of ~) op '
            ..'een opgeslagen coopgame:\nsbo nightop start: een missie starten\n'
            ..'sbo nightop shop: het winkelscherm openen\n'
            ..'sbo nightop buy: de items '
            ..'tonen\nsbo nightop buy <n>: item n kopen\nsbo challenge: uitdagingen met beoordeling'},
        {title='Dororaces',
         body="In een Dororace veranderen beide EVE's in Doro. Neem eerst een route op en race daar dan op:\nsbo "
            ..'race record <name>: opname starten\nF9: checkpoint plaatsen waar je staat\nsbo race save: route '
            ..'opslaan\nsbo race start <name>: race starten (opgeslagen coopgame)\nDe race start na een aftelling. '
            ..'Na GA! stuurt Doro als een auto en gaat hij steeds sneller. R2 of de B-toets laat hem driften. Hard '
            ..'sturen op hoge snelheid laat hem ook driften. De uitslag verschijnt aan het eind.'},
        {title='Leviathan en de vrije camera',
         body='Leviathan is een Naytiba die uit de game is geschrapt. Op een opgeslagen coopgame zet sbo leviathan '
            ..'show hem voor je neer en start een vrije camera om te filmen. sbo leviathan off haalt beide weg.\nW '
            ..'A S D of Z Q S D: vliegen\nSpace of E: omhoog\nCtrl of C: omlaag\nShift: sneller\nMuis: rondkijken'},
        {title='Instellingen',
         body='Op het tabblad Instellingen van het SBO-menu stel je de toetsen in, de partner-HUD, wie mag meedoen, '
            ..'de opgeslagen coopgames, de vechtregels en het formaat en de geluiden van het menu. De waarden staan '
            ..'in sbo-settings.txt.\nZet Taal menu op Engels om de mod in het Engels te lezen.'},
        {title='Hulp',
         body='Stel vragen of zoek een partner voor online spelen op de Discord: discord.gg/tvFApEEVfj\nSluit de game om een bug '
            ..'te melden. Stuur sbo-report.txt, sbo-link.log en UE4SS.log voordat je de game weer start.\nMother '
            ..'Sphere-illustratie door timediffer24.'},
    },
    next='Volgende',back='Terug',close='Sluiten',never='Niet meer tonen',page='Pagina %d van %d',row='Gids',
}
G.no={
    pages={
        {title='Velkommen til Stellar Blade Online',
         body='Stellar Blade Online (SBO) er en mod med to måter å spille med andre på via Steam.\nCoop: vennenes '
            ..'EVE blir med i historien din på coop-lagringen din. Verten bestemmer reglene. Foreløpig har en '
            ..'Coop-økt plass til opptil 4 spillere.\nOnline: Online-valget i hovedmenyen logger deg inn på '
            ..'SBO-serveren. Der bestemmer serveren alle reglene. Online er fortsatt under utvikling.\nDu kan åpne '
            ..'denne veiledningen igjen når som helst fra fanen «Hjelp» i SBO-menyen (F5).'},
        {title='Coop-økter',
         body='Trykk på F5 i spillverdenen for å åpne SBO-menyen på fanen «Online». Hold inne F1, eller D-pad Right '
            ..'på en kontroller, for funksjonshjulet. På fanen «Online» åpner «Vær vert for en økt» «Opprett en økt»: velg «Hvem '
            ..'kan bli med» og reglene for økten, deretter «Start». «Finn en økt» viser de åpne øktene du kan bli '
            ..'med i.\nMed «Invitasjon» sender du koden på 7 tegn fra «Kopier koden min». En som ikke står på '
            ..'Steam-vennelisten din, venter til du godtar forespørselen.\nF6: status\nF8: forlat økten\nEnter: chat'
            ..' (på en kontroller: hold inne LB og trykk på D-pad Left, eller velg «Chat» i funksjonshjulet)'
            ..'\nVed telefonkiosken i en leir åpner F5 coop-linjen på '
            ..'fanen «Online». På en kontroller: R2 åpner telefonen, R2 igjen åpner coop-linjen.'},
        {title='Coop-lagringer',
         body='Delte fiender, delte oppdrag, nattoperasjonen, Doro-løp og Leviathan krever coop-lagringer. Det er '
            ..'kopier av lagringene dine som modden lager. Modden skriver aldri til dine egne lagringsfiler og tar '
            ..'sikkerhetskopi av dem før den første kopien.\nI hovedmenyen velger du coop (kopiene) eller solo '
            ..'(dine egne lagringer).'},
        {title='En delt verden',
         body='I samme område har vanlige fiender én HP-måler for dere begge og dør på begge skjermene samtidig. De '
            ..'står på samme sted i begge spillene og går etter den som traff dem sist. Bosser deler HP og faser.\n'
            ..'Som standard teller et drap for deg hvis du kjempet eller sto innen 30 m.\nMens verten ser en '
            ..'mellomsekvens, venter gjestens spill. Delte oppdrag og gjenoppliving fra vennen er slått på som '
            ..'standard. Slå dem av på fanen «Innstillinger» i SBO-menyen.'},
        {title='Nattoperasjon',
         body='Nattoperasjon er en overlevelsesmodus i bølger som Shift Up kuttet før lansering. En operasjon har '
            ..'fem bølger på tid. Når verten starter den under en økt, deler dere tiden og poengene. For poengene '
            ..'fra en operasjon kjøper du gjenstander.\nSkriv dette i konsollen (F10 eller ~) på en '
            ..'coop-lagring:\nsbo nightop start: start en operasjon\nsbo nightop shop: åpne butikkskjermen\n'
            ..'sbo nightop buy: vis gjenstandene\nsbo '
            ..'nightop buy <n>: kjøp gjenstand n\nsbo challenge: utfordringer med karakter'},
        {title='Doro-løp',
         body='I et Doro-løp blir begge EVE-ene til Doro. Ta først opp en løype, og løp den etterpå:\nsbo race '
            ..'record <name>: start opptaket\nF9: sett et sjekkpunkt der du står\nsbo race save: lagre løypa\nsbo '
            ..'race start <name>: start løpet (coop-lagring)\nLøpet starter etter en nedtelling. Etter LØP! styres '
            ..'Doro som en bil og blir raskere over tid. R2 eller B-tasten gir drift. Krapp styring i høy fart gir '
            ..'også drift. Til slutt vises rangeringen.'},
        {title='Leviathan og frikameraet',
         body='Leviathan er en Naytiba som ble kuttet fra spillet. På en coop-lagring setter sbo leviathan show '
            ..'den foran deg og starter et frikamera for filming. sbo leviathan off fjerner begge.\nW A S D eller Z '
            ..'Q S D: fly\nMellomrom eller E: opp\nCtrl eller C: ned\nShift: raskere\nMus: se deg rundt'},
        {title='Innstillinger',
         body='Fanen «Innstillinger» i SBO-menyen stiller inn tastene, partner-HUD-en, hvem som kan bli med, '
            ..'coop-lagringene, kampreglene og menyens størrelse og lyder. Verdiene lagres i sbo-settings.txt.\n'
            ..'Sett «Menyspråk» til «Engelsk» for å lese modden på engelsk.'},
        {title='Hjelp',
         body='Still spørsmål eller finn en partner til nettspill på Discord: discord.gg/tvFApEEVfj\nFor å melde en feil, '
            ..'lukk spillet. Send sbo-report.txt, sbo-link.log og UE4SS.log før du starter det igjen.\nMother '
            ..'Sphere-illustrasjon av timediffer24.'},
    },
    next='Neste',back='Tilbake',close='Lukk',never='Ikke vis igjen',page='Side %d av %d',row='Veiledning',
}
G.pl={
    pages={
        {title='Witaj w Stellar Blade Online',
         body='Stellar Blade Online (SBO) to mod z dwoma sposobami gry z innymi przez Steam.\nCoop: EVE znajomych '
            ..'dołączają do twojej historii na twoim zapisie coop. Zasady ustala host. Na razie sesja Coop mieści '
            ..'do 4 graczy.\nOnline: pozycja Online w menu głównym loguje cię na serwer SBO. Tam wszystkie zasady '
            ..'ustala serwer. Tryb online jest jeszcze w budowie.\nTen poradnik możesz otworzyć ponownie w każdej '
            ..'chwili z karty „Pomoc” w menu SBO (F5).'},
        {title='Sesje Coop',
         body='W świecie gry naciśnij F5, aby otworzyć menu SBO na karcie „Online”. Przytrzymaj F1, a na padzie '
            ..'D-pad Right, aby otworzyć koło funkcji. Na karcie „Online” pozycja „Utwórz sesję” otwiera ekran, na którym wybierasz '
            ..'„Kto może dołączyć” i zasady sesji, a potem „Rozpocznij”. „Znajdź sesję” pokazuje otwarte sesje, do '
            ..'których możesz dołączyć.\nPrzy ustawieniu „Zaproszenie” wyślij 7-znakowy kod z „Kopiuj mój kod”. '
            ..'Osoba spoza twojej listy znajomych Steam czeka, aż ją przyjmiesz.\nF6: status\nF8: opuść '
            ..'sesję\nEnter: czat (na padzie przytrzymaj LB i naciśnij D-pad Left albo wybierz '
            ..'„Czat” w kole funkcji)\nPrzy budce telefonicznej w obozie F5 otwiera linię '
            ..'coop na karcie „Online”. Na padzie: R2 otwiera telefon, ponowne R2 otwiera linię coop.'},
        {title='Zapisy coop',
         body='Wspólni wrogowie, wspólne zadania, nocna operacja, wyścigi Doro i Leviathan działają na zapisach '
            ..'coop. To kopie twoich zapisów zrobione przez moda. Mod nigdy nie zapisuje niczego w twoich plikach '
            ..'zapisu i przed pierwszą konwersją robi ich kopię zapasową.\nW menu głównym wybierasz coop (kopie) '
            ..'albo solo (własne zapisy).'},
        {title='Wspólny świat',
         body='Na tej samej mapie zwykli wrogowie mają jeden pasek PŻ dla was obojga i giną jednocześnie na obu '
            ..'ekranach. Stoją w tym samym miejscu w obu grach i atakują tego, kto uderzył ich ostatni. Bossowie '
            ..'dzielą PŻ i fazy.\nDomyślnie zabójstwo liczy się dla ciebie, jeśli walczysz z wrogiem lub stoisz do 30 '
            ..'m od niego.\nGdy host ogląda przerywnik, gra gościa czeka. Wspólne zadania i ożywianie przez partnera '
            ..'są domyślnie włączone. Wyłącz je na karcie „Ustawienia” w menu SBO.'},
        {title='Nocna operacja',
         body='Nocna operacja to tryb przetrwania z falami wrogów, który Shift Up wyciął przed premierą. Operacja to '
            ..'pięć fal na czas. Gdy host rozpocznie ją podczas sesji, dzielicie licznik czasu i punkty. Za punkty z '
            ..'operacji kupujesz przedmioty.\nWpisz te komendy w konsoli (F10 lub ~) na zapisie coop:\nsbo nightop '
            ..'start: rozpocznij operację\nsbo nightop shop: otwórz ekran sklepu\n'
            ..'sbo nightop buy: lista przedmiotów\nsbo nightop buy <n>: kup przedmiot '
            ..'n\nsbo challenge: oceniane wyzwania'},
        {title='Wyścigi Doro',
         body='W wyścigu Doro obie EVE zmieniają się w Doro. Najpierw nagraj trasę, potem ścigaj się na niej:\nsbo '
            ..'race record <name>: zacznij nagrywanie\nF9: dodaj punkt kontrolny tam, gdzie stoisz\nsbo race save: '
            ..'zapisz trasę\nsbo race start <name>: rozpocznij wyścig (zapis coop)\nWyścig rusza po odliczaniu. Po '
            ..'sygnale START! Doro prowadzi się jak samochód i z czasem przyspiesza. R2 lub klawisz B włącza drift. '
            ..'Ostry skręt przy dużej prędkości też powoduje drift. Na koniec pojawia się klasyfikacja.'},
        {title='Leviathan i wolna kamera',
         body='Leviathan to Naytiba. Został wycięty z gry. Na zapisie coop komenda sbo leviathan show stawia go '
            ..'przed tobą i włącza wolną kamerę do filmowania. sbo leviathan off usuwa jedno i drugie.\nW A S D lub '
            ..'Z Q S D: lot\nSpace lub E: w górę\nCtrl lub C: w dół\nShift: szybciej\nMysz: rozglądanie się'},
        {title='Ustawienia',
         body='Na karcie „Ustawienia” w menu SBO ustawisz klawisze, HUD partnera, to, kto może dołączyć, zapisy '
            ..'coop, zasady walki oraz rozmiar i dźwięki menu. Wartości trafiają do sbo-settings.txt.\nUstaw „Język '
            ..'menu” na „English”, aby czytać moda po angielsku.'},
        {title='Pomoc',
         body='Zadawaj pytania lub znajdź partnera do gry online na Discordzie: discord.gg/tvFApEEVfj\nAby zgłosić błąd, '
            ..'zamknij grę. Zanim uruchomisz ją ponownie, wyślij sbo-report.txt, sbo-link.log i '
            ..'UE4SS.log.\nGrafika Mother Sphere: timediffer24.'},
    },
    next='Dalej',back='Wstecz',close='Zamknij',never='Nie pokazuj więcej',page='Strona %d z %d',row='Poradnik',
}
G.pt={
    pages={
        {title='Bem-vindo ao Stellar Blade Online',
         body='O Stellar Blade Online (SBO) é um mod com duas formas de jogar com outros através do Steam.\nCoop: '
            ..'as EVE dos teus amigos entram na tua história nos teus dados guardados coop. O anfitrião decide as '
            ..'regras. Por agora, uma sessão Coop aceita até 4 jogadores.\nOnline: a opção Online do menu '
            ..'principal liga-te ao servidor SBO. Aí o servidor decide todas as regras. O modo online ainda está '
            ..'em desenvolvimento.\nPodes voltar a abrir este guia a qualquer momento no separador Ajuda do menu '
            ..'SBO (F5).'},
        {title='Sessões Coop',
         body='Prime F5 no mundo para abrir o menu SBO no separador Online. Mantém F1 premido, ou D-pad Right num '
            ..'comando, para a roda de funções. No separador Online, Criar uma sessão abre um ecrã onde escolhes Quem pode entrar e '
            ..'as regras da sessão; depois escolhe Começar. Procurar uma sessão mostra as sessões abertas em que '
            ..'podes entrar.\nCom Convite, usa Copiar o meu código e envia o código de 7 caracteres. Quem não '
            ..'estiver na tua lista de amigos Steam espera até o aceitares.\nF6: estado\nF8: sair da sessão\nEnter: '
            ..'chat (num comando, mantém LB premido e prime D-pad Left, ou escolhe Chat na roda de funções)'
            ..'\nNa cabine telefónica de um acampamento, F5 abre a linha coop '
            ..'no separador Online. No comando: R2 abre o telefone e R2 outra vez abre a linha coop.'},
        {title='Dados guardados coop',
         body='Os inimigos partilhados, as missões partilhadas, a operação noturna, as corridas de Doro e Leviathan '
            ..'funcionam com dados guardados coop. São cópias dos teus dados guardados feitas pelo mod. O mod nunca '
            ..'escreve nos teus ficheiros de dados guardados e faz uma cópia de segurança deles antes da primeira '
            ..'cópia.\nNo menu principal escolhes jogar em coop (as cópias) ou a solo (os teus dados guardados).'},
        {title='Um mundo partilhado',
         body='No mesmo mapa, os inimigos comuns têm uma só barra de PV para os dois e morrem nos dois ecrãs ao mesmo '
            ..'tempo. Ficam no mesmo sítio nos dois jogos e vão atrás de quem lhes acertou por último. Os bosses '
            ..'partilham os PV e as fases.\nPor predefinição, um inimigo abatido conta para ti se o combateste ou '
            ..'estavas a menos de 30 m.\nEnquanto o anfitrião vê uma cinemática, o jogo do convidado espera. As '
            ..'missões partilhadas e a reanimação pelo teu parceiro estão ativadas por predefinição. Desativa-as no '
            ..'separador Definições do menu SBO.'},
        {title='Operação noturna',
         body='A operação noturna é um modo de sobrevivência por vagas que a Shift Up cortou antes do lançamento. Cada '
            ..'operação tem cinco vagas cronometradas. Se o anfitrião a iniciar durante uma sessão, partilham o '
            ..'cronómetro e a pontuação. Com os pontos de uma operação compras objetos.\nEscreve isto na consola (F10 '
            ..'ou ~) com dados guardados coop:\nsbo nightop start: iniciar uma operação\n'
            ..'sbo nightop shop: abrir o ecrã da loja\n'
            ..'sbo nightop buy: ver os '
            ..'objetos\nsbo nightop buy <n>: comprar o objeto n\nsbo challenge: desafios com classificação'},
        {title='Corridas de Doro',
         body='Numa corrida de Doro, as duas EVE transformam-se em Doro. Primeiro grava um percurso e depois corre '
            ..'nele:\nsbo race record <name>: começar a gravar\nF9: colocar um ponto de controlo onde estás\nsbo '
            ..'race save: guardar o percurso\nsbo race start <name>: iniciar a corrida (dados guardados coop)\nA '
            ..'corrida começa após uma contagem decrescente. Depois do JÁ!, o Doro comporta-se como um carro e acelera '
            ..'com o tempo. R2 ou a tecla B fazem derrapar. Virar com força a alta velocidade também faz derrapar. A '
            ..'classificação aparece no fim.'},
        {title='Leviathan e a câmara livre',
         body='Leviathan é um Naytiba cortado do jogo. Com dados guardados coop, sbo leviathan show coloca-o à tua '
            ..'frente e liga uma câmara livre para filmar. sbo leviathan off remove os dois.\nW A S D ou Z Q S D: '
            ..'voar\nSpace ou E: subir\nCtrl ou C: descer\nShift: mais rápido\nRato: olhar em volta'},
        {title='Definições',
         body='O separador Definições do menu SBO define as teclas, o HUD do parceiro, quem pode entrar, os dados '
            ..'guardados coop, as regras de combate e o tamanho e os sons do menu. Os valores ficam guardados em '
            ..'sbo-settings.txt.\nMuda Idioma do menu para Inglês para ler o mod em inglês.'},
        {title='Ajuda',
         body='Faz perguntas ou encontra um parceiro para jogar online no Discord: discord.gg/tvFApEEVfj\nPara comunicar um '
            ..'erro, fecha o jogo. Antes de o voltares a iniciar, envia sbo-report.txt, sbo-link.log e '
            ..'UE4SS.log.\nArte da Mother Sphere por timediffer24.'},
    },
    next='Seguinte',back='Retroceder',close='Fechar',never='Não voltar a mostrar',page='Página %d de %d',row='Guia',
}
G['pt-BR']={
    pages={
        {title='Boas-vindas ao Stellar Blade Online',
         body='O Stellar Blade Online (SBO) é um mod com duas formas de jogar com outras pessoas pelo '
            ..'Steam.\nCoop: as EVEs dos seus amigos entram na sua história no seu jogo salvo coop. O anfitrião '
            ..'decide as regras. Por enquanto, uma sessão Coop tem até 4 jogadores.\nOnline: a opção Online do '
            ..'Menu Principal conecta você ao servidor SBO. Lá o servidor decide todas as regras. O modo online '
            ..'ainda está em desenvolvimento.\nAbra este guia de novo quando quiser pela aba Ajuda do menu SBO '
            ..'(F5).'},
        {title='Sessões Coop',
         body='Aperte F5 no mundo do jogo para abrir o menu SBO na aba Online. Segure F1, ou D-pad Right no '
            ..'controle, para a roda de funções. Na aba Online, Hospedar uma sessão abre Criar uma sessão: escolha Quem pode '
            ..'entrar e as regras da sessão, depois Começar. Encontrar uma sessão mostra as sessões abertas em que '
            ..'você pode entrar.\nCom Convite, envie o código de 7 caracteres de Copiar meu código. Quem não está na '
            ..'sua lista de amigos do Steam espera até você aceitar.\nF6: status\nF8: sair da sessão\nEnter: chat'
            ..' (no controle, segure LB e aperte D-pad Left, ou escolha Chat na roda de funções)'
            ..'\nNa cabine telefônica de um acampamento, F5 abre a linha coop na '
            ..'aba Online. No controle: R2 abre o telefone e R2 de novo abre a linha coop.'},
        {title='Jogos salvos coop',
         body='Inimigos compartilhados, missões compartilhadas, Operação Noturna, corridas de Doro e Leviathan usam '
            ..'jogos salvos coop. São cópias dos seus jogos salvos feitas pelo mod. Ele nunca grava nos seus '
            ..'próprios jogos salvos e faz um backup deles antes da primeira cópia.\nNo Menu Principal, você escolhe '
            ..'coop (as cópias) ou solo (seus próprios jogos salvos).'},
        {title='Um mundo compartilhado',
         body='No mesmo mapa, inimigos comuns têm uma barra de PV para vocês dois e morrem nas duas telas ao mesmo '
            ..'tempo. Eles ficam no mesmo lugar nos dois jogos e vão atrás de quem os atingiu por último. Chefes '
            ..'compartilham os PV e as fases.\nPor padrão, um abate conta para você se você combateu ou estava a até '
            ..'30 m.\nEnquanto o anfitrião assiste a uma cinemática, o jogo do convidado espera. Missões '
            ..'compartilhadas e reanimação pelo seu amigo vêm ativadas por padrão. Desative-as na aba Configurações '
            ..'do menu SBO.'},
        {title='Operação Noturna',
         body='A Operação Noturna é um modo de sobrevivência em ondas que a Shift Up cortou antes do lançamento. Uma '
            ..'operação tem cinco ondas cronometradas. Quando o anfitrião inicia uma durante a sessão, vocês dividem '
            ..'o cronômetro e a pontuação. Os pontos de uma operação servem para comprar itens.\nDigite estes '
            ..'comandos no console (F10 ou ~) em um jogo salvo coop:\nsbo nightop start: iniciar uma '
            ..'operação\nsbo nightop shop: abrir a tela da loja\n'
            ..'sbo nightop buy: listar os itens\nsbo nightop buy <n>: comprar o item n\nsbo challenge: '
            ..'desafios com nota'},
        {title='Corridas de Doro',
         body='Na corrida de Doro, as duas EVEs viram Doro. Grave um percurso primeiro e depois corra nele:\nsbo '
            ..'race record <name>: começar a gravar\nF9: colocar um checkpoint onde você está\nsbo race save: '
            ..'salvar o percurso\nsbo race start <name>: começar a corrida (jogo salvo coop)\nA corrida começa '
            ..'após uma contagem regressiva. Depois do VAI!, o Doro se controla como um carro e acelera com o tempo. '
            ..'R2 ou a tecla B faz drift. Virar forte em alta velocidade também faz drift. A classificação aparece '
            ..'no final.'},
        {title='Leviathan e a câmera livre',
         body='Leviathan é um Naytiba cortado do jogo. Em um jogo salvo coop, sbo leviathan show coloca o '
            ..'Leviathan na sua frente e inicia uma câmera livre para filmar. sbo leviathan off remove os dois.\nW '
            ..'A S D ou Z Q S D: voar\nSpace ou E: subir\nCtrl ou C: descer\nShift: mais rápido\nMouse: olhar em '
            ..'volta'},
        {title='Configurações',
         body='A aba Configurações do menu SBO define as teclas, o HUD do parceiro, quem pode entrar, os jogos salvos '
            ..'coop, as regras de combate e o tamanho e os sons do menu. Os valores ficam em sbo-settings.txt.\n'
            ..'Mude Idioma do menu para Inglês para ler o mod em inglês.'},
        {title='Ajuda',
         body='Tire dúvidas ou encontre um parceiro para jogar online no Discord: discord.gg/tvFApEEVfj\nPara relatar um bug, '
            ..'feche o jogo. Antes de abrir de novo, envie sbo-report.txt, sbo-link.log e UE4SS.log.\nArte da '
            ..'Mother Sphere por timediffer24.'},
    },
    next='Avançar',back='Voltar',close='Fechar',never='Não mostrar de novo',page='Página %d de %d',row='Guia',
}
G.ru={
    pages={
        {title='Добро пожаловать в Stellar Blade Online',
         body='Stellar Blade Online (SBO) — мод, в котором можно играть с другими через Steam двумя '
            ..'способами.\nКооператив: EVE ваших друзей присоединяются к вашей истории на вашем кооперативном '
            ..'сохранении. Правила задает хост. Пока в кооперативной сессии может быть до 4 игроков.\nОнлайн: '
            ..'пункт "Онлайн" в главном меню подключает вас к серверу SBO. Там все правила задает сервер. Онлайн '
            ..'еще в разработке.\nЭто руководство можно снова открыть в любой момент на вкладке "Справка" меню SBO '
            ..'(F5).'},
        {title='Кооперативные сессии',
         body='Нажмите F5 в игровом мире, чтобы открыть меню SBO на вкладке "Онлайн". Удерживайте F1 или на '
            ..'контроллере D-pad Right, чтобы открыть колесо функций. На вкладке "Онлайн" строка "Создать сессию" открывает экран, '
            ..'где вы выбираете "Кто может присоединиться" и правила сессии, затем "Начать". "Найти сессию" '
            ..'показывает открытые сессии, к которым можно присоединиться.\nПри значении "По приглашению" отправьте '
            ..'код из 7 символов, полученный через "Скопировать мой код". Игрок не из вашего списка друзей Steam '
            ..'ждёт, пока вы его примете.\nF6: статус\nF8: покинуть сессию\nEnter: чат'
            ..' (на контроллере удерживайте LB и нажмите D-pad Left или выберите "Чат" в колесе функций)'
            ..'\nУ телефонной будки в лагере F5 открывает линию кооператива на вкладке "Онлайн".'
            ..' На геймпаде: R2, затем ещё раз R2.'},
        {title='Кооперативные сохранения',
         body='Общие враги, общие задания, ночная операция, гонки Доро и Leviathan требуют кооперативных сохранений. '
            ..'Это копии ваших сохранений, которые создает мод. Он никогда не записывает в ваши собственные файлы '
            ..'сохранений и делает их резервную копию перед первым копированием.\nВ главном меню вы выбираете '
            ..'кооператив (копии) или одиночную игру (свои сохранения).'},
        {title='Общий мир',
         body='В одной локации у обычных врагов одна полоска ОЗ на вас обоих, и они погибают на обоих экранах сразу. '
            ..'Они стоят на одном и том же месте в обеих играх и атакуют того, кто ударил их последним. Боссы делят '
            ..'ОЗ и фазы.\nПо умолчанию убийство засчитывается вам, если вы сражались или были не дальше 30 м.\nПока '
            ..'хост смотрит заставку, игра гостя ждет. Общие задания и оживление другом по умолчанию включены. '
            ..'Выключите их на вкладке "Настройки" меню SBO.'},
        {title='Ночная операция',
         body='Ночная операция — режим выживания против волн врагов, который Shift Up вырезала до релиза. В операции '
            ..'пять волн на время. Если хост запускает ее во время сессии, у вас общие таймер и очки. За очки из '
            ..'операций можно купить предметы.\nВведите в консоли (F10 или ~) на кооперативном сохранении:\nsbo '
            ..'nightop start: начать операцию\nsbo nightop shop: открыть экран магазина\n'
            ..'sbo nightop buy: список предметов\nsbo nightop buy <n>: купить '
            ..'предмет n\nsbo challenge: испытания с оценкой'},
        {title='Гонки Доро',
         body='В гонке Доро обе EVE превращаются в Доро. Сначала запишите трассу, затем проведите на ней '
            ..'гонку:\nsbo race record <name>: начать запись\nF9: поставить контрольную точку там, где вы '
            ..'стоите\nsbo race save: сохранить трассу\nsbo race start <name>: начать гонку (кооперативное '
            ..'сохранение)\nГонка начинается после обратного отсчета. После "МАРШ!" Доро управляется как машина и со '
            ..'временем разгоняется. R2 или клавиша B: занос. Резкий поворот на скорости тоже вызывает занос. В '
            ..'конце показывается таблица мест.'},
        {title='Leviathan и свободная камера',
         body='Leviathan — это Naytiba, вырезанная из игры. На кооперативном сохранении sbo leviathan show ставит '
            ..'Leviathan перед вами и включает свободную камеру для съемки. sbo leviathan off убирает и то, и '
            ..'другое.\nW A S D или Z Q S D: полет\nПробел или E: вверх\nCtrl или C: вниз\nShift: быстрее\nМышь: '
            ..'обзор'},
        {title='Настройки',
         body='Вкладка "Настройки" меню SBO задает клавиши, HUD партнера, кто может присоединиться, кооперативные '
            ..'сохранения, правила боя, размер меню и его звуки. Значения хранятся в sbo-settings.txt.\nЧтобы читать '
            ..'мод на английском, выберите для "Язык меню" значение "English".'},
        {title='Помощь',
         body='Задавайте вопросы или ищите партнера для онлайн-игры в Discord: discord.gg/tvFApEEVfj\nЧтобы сообщить '
            ..'об ошибке, закройте игру. Перед следующим запуском отправьте sbo-report.txt, sbo-link.log и '
            ..'UE4SS.log.\nАрт Mother Sphere: timediffer24.'},
    },
    next='Далее',back='Назад',close='Закрыть',never='Больше не показывать',page='Страница %d из %d',row='Руководство',
}
G.sv={
    pages={
        {title='Välkommen till Stellar Blade Online',
         body='Stellar Blade Online (SBO) är en mod med två sätt att spela med andra via Steam.\nCoop: dina '
            ..'vänners EVE går med i din berättelse på din coop-sparfil. Värden bestämmer reglerna. Just nu '
            ..'rymmer en Coop-session upp till 4 spelare.\nOnline: valet Online i huvudmenyn loggar in dig på '
            ..'SBO-servern. Där bestämmer servern alla regler. Online är fortfarande under utveckling.\nÖppna den '
            ..'här guiden igen när som helst från fliken Hjälp i SBO-menyn (F5).'},
        {title='Coop-sessioner',
         body='Tryck på F5 i spelvärlden för att öppna SBO-menyn på fliken Online. Håll in F1, eller D-pad Right på '
            ..'handkontrollen, för funktionshjulet. På fliken Online öppnar Bli värd för en session Skapa en session: välj Vem '
            ..'kan gå med och sessionsreglerna, sedan Starta. Hitta en session visar de öppna sessioner du kan gå '
            ..'med i.\nMed Inbjudan skickar du den 7 tecken långa koden från Kopiera min kod. Någon som inte finns '
            ..'bland dina Steam-vänner väntar tills du accepterar personen.\nF6: status\nF8: lämna sessionen\nEnter: '
            ..'chatt (håll in LB och tryck på D-pad Left på handkontrollen, eller välj Chatt i funktionshjulet)'
            ..'\nVid en telefonkiosk i ett läger öppnar F5 '
            ..'coop-linjen på fliken Online. På en handkontroll: R2 öppnar telefonen, R2 igen öppnar coop-linjen.'},
        {title='Sparfiler för coop',
         body='Delade fiender, delade uppdrag, nattinsatsen, Dorolopp och Leviathan körs på coop-sparfiler. Det är '
            ..'kopior av dina sparfiler som modden gör. Modden skriver aldrig till dina egna sparfiler och '
            ..'säkerhetskopierar dem före den första konverteringen.\nI huvudmenyn väljer du coop (kopiorna) eller '
            ..'solo (dina egna sparfiler).'},
        {title='En delad värld',
         body='På samma karta har vanliga fiender en gemensam hälsomätare för er båda och dör på båda skärmarna '
            ..'samtidigt. De står på samma plats i båda spelen och går efter den som träffade dem sist. Bossar delar '
            ..'hälsa och faser.\nSom standard räknas en dödad fiende som din om du bekämpade den eller stod inom 30 '
            ..'m.\nNär värden tittar på en mellansekvens väntar gästens spel. Som standard är delade uppdrag på och '
            ..'din vän kan återuppliva dig. Båda slås av på fliken Inställningar i SBO-menyn.'},
        {title='Nattinsats',
         body='Nattinsatsen är ett överlevnadsläge med vågor som Shift Up tog bort före lanseringen. En insats har '
            ..'fem tidsbegränsade vågor. När värden startar den under en session delar ni tiden och poängen. För '
            ..'poängen från en insats kan du köpa föremål.\nSkriv detta i konsolen (F10 eller ~) på en '
            ..'coop-sparfil:\nsbo nightop start: starta en insats\nsbo nightop shop: öppna butiksskärmen\n'
            ..'sbo nightop buy: visa föremålen\nsbo nightop '
            ..'buy <n>: köp föremål n\nsbo challenge: betygsatta utmaningar'},
        {title='Dorolopp',
         body='I ett Dorolopp förvandlas båda EVE till Doro. Spela först in en bana och kör sedan på den:\nsbo race '
            ..'record <name>: börja spela in\nF9: sätt en checkpoint där du står\nsbo race save: spara banan\nsbo '
            ..'race start <name>: starta loppet (coop-sparfil)\nLoppet startar efter en nedräkning. Efter KÖR! '
            ..'styrs Doro som en bil och blir snabbare med tiden. R2 eller tangenten B ger drift. Att svänga hårt i '
            ..'hög fart ger också drift. Placeringarna visas i slutet.'},
        {title='Leviathan och den fria kameran',
         body='Leviathan är en Naytiba som togs bort ur spelet. På en coop-sparfil placerar sbo leviathan show den '
            ..'framför dig och startar en fri kamera för filmning. sbo leviathan off tar bort båda.\nW A S D eller '
            ..'Z Q S D: flyg\nSpace eller E: upp\nCtrl eller C: ner\nSkift: snabbare\nMus: se dig omkring'},
        {title='Inställningar',
         body='Fliken Inställningar i SBO-menyn ställer in tangenterna, medspelarens HUD, vem som kan gå med, '
            ..'coop-sparfilerna, stridsreglerna, menyns storlek och dess ljud. Värdena sparas i sbo-settings.txt.\n'
            ..'Sätt Menyspråk till Engelska för att läsa modden på engelska.'},
        {title='Hjälp',
         body='Ställ frågor eller hitta en medspelare för onlinespel på Discord: discord.gg/tvFApEEVfj\nStäng spelet om '
            ..'du vill rapportera ett fel. Skicka sbo-report.txt, sbo-link.log och UE4SS.log innan du startar det '
            ..'igen.\nMother Sphere-illustration av timediffer24.'},
    },
    next='Nästa',back='Tillbaka',close='Stäng',never='Visa inte igen',page='Sida %d av %d',row='Guide',
}
G.th={
    pages={
        {title='ยินดีต้อนรับสู่ Stellar Blade Online',
         body='Stellar Blade Online (SBO) เป็นม็อดสำหรับเล่นกับผู้อื่นผ่าน Steam\nCoop: EVE '
            ..'ของเพื่อนเข้าร่วมเรื่องราวของคุณบนเซฟ coop ของคุณ โฮสต์เป็นผู้กำหนดกฎ ตอนนี้เซสชัน Coop '
            ..'หนึ่งรองรับผู้เล่นได้สูงสุด 4 คน\nออนไลน์: ตัวเลือก [ออนไลน์] ในเมนูหลักจะเข้าสู่ระบบเซิร์ฟเวอร์ '
            ..'SBO ที่นั่นเซิร์ฟเวอร์เป็นผู้กำหนดกฎทั้งหมด โหมดออนไลน์ยังอยู่ระหว่างการพัฒนา\nเปิดคู่มือนี้อีก'
            ..'ครั้งได้ทุกเมื่อจากแท็บ [ช่วยเหลือ] ของเมนู SBO (F5)'},
        {title='เซสชัน Coop',
         body='กด F5 ในโลกของเกมเพื่อเปิดเมนู SBO ที่แท็บ [ออนไลน์] กด F1 ค้างไว้ หรือบนคอนโทรลเลอร์ให้กด D-pad '
            ..'Right ค้างไว้ เพื่อเปิดวงล้อฟังก์ชัน ที่แท็บ [ออนไลน์] [โฮสต์เซสชัน] จะเปิด [สร้างเซสชัน] ให้เลือก '
            ..'[ใครเข้าร่วมได้] และกฎของเซสชัน แล้วกด [เริ่ม] ส่วน [ค้นหาเซสชัน] '
            ..'จะแสดงเซสชันที่คุณเข้าร่วมได้\nถ้าเลือก [คำเชิญ] ให้ใช้ [คัดลอกโค้ดของฉัน] แล้วส่งโค้ด 7 '
            ..'ตัวให้อีกฝ่าย คนที่ไม่ใช่เพื่อน Steam ของคุณจะรอจนกว่าคุณจะกดรับ\nF6: สถานะ\nF8: ออกจากเซสชัน\nEnter: '
            ..'แชท (บนคอนโทรลเลอร์ให้กด LB ค้างไว้แล้วกด D-pad Left หรือเลือก [แชท] ในวงล้อฟังก์ชัน)'
            ..'\nที่ตู้โทรศัพท์ในแคมป์ F5 จะเปิดสายโคออปในแท็บ [ออนไลน์]'
            ..' บนคอนโทรลเลอร์ กด R2 เพื่อเปิดโทรศัพท์ แล้วกด R2 อีกครั้งเพื่อเปิดสายโคออป'},
        {title='เซฟ coop',
         body='ศัตรูร่วม แชร์เควสต์ ปฏิบัติการกลางคืน โดโรเรซ และ Leviathan ทำงานบนเซฟ coop ซึ่งเป็นสำเนาเซฟของคุณที่ม็อดสร้างขึ้น '
            ..'ม็อดไม่เขียนลงไฟล์เซฟของคุณเองเลย และสำรองไฟล์เหล่านั้นไว้ก่อนคัดลอกครั้งแรก\nที่เมนูหลัก ให้เลือกเล่น coop (สำเนา) '
            ..'หรือเล่นคนเดียว (เซฟของคุณเอง)'},
        {title='โลกร่วมกัน',
         body='ในแผนที่เดียวกัน ศัตรูทั่วไปมีแถบ HP เดียวสำหรับทั้งสองคน และตายบนทั้งสองจอพร้อมกัน '
            ..'ศัตรูอยู่ตำแหน่งเดียวกันในทั้งสองเกม และไล่ตามคนที่ตีมันล่าสุด บอสใช้ HP และเฟสร่วมกัน\nโดยค่าเริ่มต้น '
            ..'คุณจะได้รางวัลจากศัตรูที่ตาย ถ้าคุณได้ต่อสู้หรืออยู่ในระยะ 30 ม.\nขณะที่โฮสต์ดูคัตซีน '
            ..'เกมของผู้เข้าร่วมจะรอ แชร์เควสต์และการให้เพื่อนชุบชีวิตเปิดอยู่โดยค่าเริ่มต้น ปิดได้ในแท็บ [ตั้งค่า] '
            ..'ของเมนู SBO'},
        {title='ปฏิบัติการกลางคืน',
         body='ปฏิบัติการกลางคืนคือโหมดเอาชีวิตรอดแบบเป็นคลื่นที่ Shift Up ตัดออกก่อนวางจำหน่าย หนึ่งรอบมี 5 คลื่นแบบจับเวลา '
            ..'เมื่อโฮสต์เริ่มระหว่างเซสชัน คุณทั้งสองจะใช้ตัวจับเวลาและคะแนนร่วมกัน แต้มจากแต่ละรอบใช้ซื้อไอเท็ม\nพิมพ์คำสั่งเหล่านี้ในคอนโซล '
            ..'(F10 หรือ ~) บนเซฟ coop:\nsbo nightop start: เริ่มรอบ\nsbo nightop shop: เปิดหน้าจอร้านค้า\n'
            ..'sbo nightop buy: ดูรายการไอเท็ม\nsbo nightop buy '
            ..'<n>: ซื้อไอเท็มลำดับ n\nsbo challenge: ชาเลนจ์ที่ให้เกรด'},
        {title='โดโรเรซ',
         body='ในโดโรเรซ EVE ทั้งสองคนจะกลายเป็นโดโร บันทึกเส้นทางก่อน แล้วแข่งบนเส้นทางนั้น:\nsbo race record <name>: '
            ..'เริ่มบันทึก\nF9: เพิ่มเช็กพอยต์ตรงที่คุณยืน\nsbo race save: บันทึกเส้นทาง\nsbo race start <name>: เริ่มการแข่ง (เซฟ '
            ..'coop)\nการแข่งเริ่มหลังนับถอยหลัง หลังขึ้น "ไป!" โดโรจะบังคับเหมือนรถและเร็วขึ้นเรื่อยๆ กด R2 หรือปุ่ม B เพื่อดริฟต์ '
            ..'เลี้ยวแรงตอนเร็วก็ดริฟต์ได้เหมือนกัน อันดับจะแสดงตอนจบ'},
        {title='Leviathan และกล้องอิสระ',
         body='Leviathan คือ Naytiba ที่ถูกตัดออกจากเกม บนเซฟ coop คำสั่ง sbo leviathan show '
            ..'จะวางมันไว้ตรงหน้าคุณและเปิดกล้องอิสระสำหรับถ่ายวิดีโอ คำสั่ง sbo leviathan off จะเอาทั้งสองอย่างออก\nW A S D หรือ Z Q '
            ..'S D: บิน\nSpace หรือ E: ขึ้น\nCtrl หรือ C: ลง\nShift: เร็วขึ้น\nเมาส์: มองรอบๆ'},
        {title='ตั้งค่า',
         body='แท็บ [ตั้งค่า] ของเมนู SBO ใช้ตั้งปุ่ม HUD ของคู่หู ใครเข้าร่วมได้ เซฟ coop กฎการต่อสู้ ขนาดเมนู '
            ..'และเสียงเมนู ค่าต่างๆ เก็บไว้ใน sbo-settings.txt\nตั้ง [ภาษาเมนู] เป็น [English] '
            ..'เพื่ออ่านม็อดเป็นภาษาอังกฤษ'},
        {title='ช่วยเหลือ',
         body='ถามคำถามหรือหาคู่หูเล่นออนไลน์ได้ใน Discord: discord.gg/tvFApEEVfj\nหากจะรายงานบั๊ก ให้ปิดเกมก่อน และก่อนเปิดเกมอีกครั้ง '
            ..'ให้ส่ง sbo-report.txt, sbo-link.log และ UE4SS.log\nภาพ Mother Sphere โดย timediffer24'},
    },
    next='ถัดไป',back='กลับ',close='ปิด',never='ไม่ต้องแสดงอีก',page='หน้า %d จาก %d',row='คู่มือ',
}
G.tr={
    pages={
        {title="Stellar Blade Online'a hoş geldin",
         body='Stellar Blade Online (SBO), Steam üzerinden başkalarıyla iki şekilde oynamanı sağlayan bir '
            .."moddur.\nCoop: arkadaşlarının EVE'leri coop kaydında senin hikâyene katılır. Kuralları ev sahibi "
            ..'belirler. Şimdilik bir Coop oturumunda en fazla 4 oyuncu olabilir.\nÇevrim içi: ana menüdeki Çevrim '
            ..'içi seçeneği seni SBO sunucusuna bağlar. Orada tüm kuralları sunucu belirler. Çevrim içi mod hâlâ '
            ..'geliştiriliyor.\nBu rehberi istediğin zaman SBO menüsünün Yardım sekmesinden (F5) yeniden '
            ..'açabilirsin.'},
        {title='Coop oturumları',
         body="SBO menüsünü Çevrimiçi sekmesinde açmak için oyun dünyasında F5'e bas. Fonksiyon çarkı için F1'i, "
            .."kumandada D-pad Right'ı basılı tut. Çevrimiçi sekmesinde Oturum kur, Oturum oluştur ekranını açar: Kimler "
            .."katılabilir ayarını ve oturum kurallarını seç, sonra Başlat'a bas. Oturum bul, katılabileceğin açık "
            ..'oturumları listeler.\nDavet seçiliyse Kodumu kopyala ile aldığın 7 karakterlik kodu gönder. Steam '
            ..'arkadaşın olmayan biri, sen kabul edene kadar bekler.\nF6: durum\nF8: oturumdan ayrıl\nEnter: sohbet'
            .." (kumandada LB'yi basılı tutup D-pad Left'e bas ya da fonksiyon çarkında Sohbet'i seç)"
            .."\nBir kampın telefon kulübesinde F5, coop hattını Çevrimiçi "
            ..'sekmesinde açar. Kumandada: R2 telefonu açar, tekrar R2 coop hattını açar.'},
        {title='Coop kayıtları',
         body='Ortak düşmanlar, ortak görevler, Gece Operasyonu, Doro yarışları ve Leviathan coop kayıtlarında '
            ..'çalışır. Bunlar, modun senin kayıtlarından aldığı kopyalardır. Mod senin kayıt dosyalarına asla '
            ..'yazmaz ve ilk kopyadan önce onları yedekler.\nAna menüde coop (kopyalar) ile tek başına (kendi '
            ..'kayıtların) arasında seçim yaparsın.'},
        {title='Ortak bir dünya',
         body='Aynı haritada sıradan düşmanların ikiniz için tek bir can çubuğu vardır ve iki ekranda aynı anda '
            ..'ölürler. İki oyunda da aynı yerde durur ve onlara en son kim vurduysa onun peşine düşerler. Baş '
            ..'düşmanlar canlarını ve aşamalarını paylaşır.\nVarsayılan olarak, savaştıysan ya da 30 m içindeysen '
            ..'öldürme sana sayılır.\nEv sahibi ara sahne izlerken misafirin oyunu bekler. Ortak görevler ve '
            ..'arkadaşının seni diriltmesi varsayılan olarak açıktır. Bunları SBO menüsünün Ayarlar sekmesinden '
            ..'kapat.'},
        {title='Gece Operasyonu',
         body="Gece Operasyonu, Shift Up'ın oyun çıkmadan önce kaldırdığı, dalgalara karşı hayatta kalma modudur. "
            ..'Bir operasyonda süreli beş dalga vardır. Ev sahibi oturum sırasında başlatınca süreyi ve puanı '
            ..'paylaşırsınız. Operasyondan kazanılan puanlarla eşya alınır.\nBunları bir coop kaydındayken konsola '
            ..'(F10 ya da ~) yaz:\nsbo nightop start: operasyon başlat\nsbo nightop shop: mağaza ekranını aç\n'
            ..'sbo nightop buy: eşyaları listele\nsbo '
            ..'nightop buy <n>: n numaralı eşyayı al\nsbo challenge: puanlanan meydan okumalar'},
        {title='Doro yarışları',
         body="Doro yarışında iki oyuncunun EVE'si de Doro'ya dönüşür. Önce bir parkur kaydet, sonra o parkurda "
            ..'yarış:\nsbo race record <name>: kaydı başlat\nF9: durduğun yere kontrol noktası koy\nsbo race save: '
            ..'parkuru kaydet\nsbo race start <name>: yarışı başlat (coop kaydı)\nYarış bir geri sayımdan sonra '
            ..'başlar. BAŞLA! yazısından sonra Doro araba gibi sürülür ve zamanla hızlanır. R2 ya da B tuşu drift '
            ..'yaptırır. Hızlıyken sert dönmek de drift yaptırır. Sıralama sonda görünür.'},
        {title='Leviathan ve serbest kamera',
         body="Leviathan, oyundan çıkarılmış bir Naytiba'dır. Bir coop kaydında sbo leviathan show onu önüne "
            ..'yerleştirir ve çekim için serbest kamerayı başlatır. sbo leviathan off ikisini de kaldırır.\nW A S D '
            ..'ya da Z Q S D: uç\nSpace ya da E: yukarı\nCtrl ya da C: aşağı\nShift: daha hızlı\nFare: etrafa bak'},
        {title='Ayarlar',
         body="SBO menüsünün Ayarlar sekmesi tuşları, takım arkadaşı HUD'unu, kimlerin katılabileceğini, coop "
            .."kayıtlarını, çatışma kurallarını, menünün boyutunu ve seslerini ayarlar. Değerler sbo-settings.txt "
            .."dosyasında saklanır.\nModu İngilizce okumak için Menü dili ayarını English yap."},
        {title='Yardım',
         body="Discord'da soru sor ya da çevrim içi oyun arkadaşı bul: discord.gg/tvFApEEVfj\nHata bildirmek için oyunu kapat. "
            ..'Oyunu yeniden başlatmadan önce sbo-report.txt, sbo-link.log ve UE4SS.log dosyalarını '
            ..'gönder.\nMother Sphere çizimi: timediffer24.'},
    },
    next='İleri',back='Geri',close='Kapat',never='Bir daha gösterme',page='Sayfa %d / %d',row='Rehber',
}
G['zh-Hans']={
    pages={
        {title='欢迎来到Stellar Blade Online',
         body='Stellar Blade Online（SBO）是一个通过Steam与他人一起玩的模组。\n'
            ..'合作：好友的EVE在你的合作存档中加入你的故事，规则由房主决定。目前一个合作房间最多4名玩家。\n在线：主'
            ..'菜单的“在线”会登录SBO服务器，那里的所有规则由服务器决定。在线模式仍在开发中。\n随时可在SBO菜单的“帮'
            ..'助”标签页（F5）中再次打开本指南。'},
        {title='合作房间',
         body='在游戏世界中按F5会在“在线”标签页打开SBO菜单。按住F1（手柄上按住D-pad Right）打开功能轮盘。在“在线”标签页，“创建房间”会打开设置界面：选择“谁可以加入”和房间规则，然后选“开始”。“查找房间”'
            ..'会列出你可以加入的房间。\n选择“邀请”时，用“复制我的房间码”复制7位房间码，发给对方。不是你Steam好友的玩家要等你接受。\nF6：状态\nF8：离开房间\nEnter：聊天'
            ..'（手柄上按住LB再按D-pad Left，或在功能轮盘中选择“聊天”）'
            ..'\n在营地的电话亭旁，F5会在“在线”标签页打开合作线路。'
            ..'使用手柄时，R2打开电话，再按R2打开合作线路。'},
        {title='合作存档',
         body='共享敌人、共享任务、暗夜行动、Doro竞速和Leviathan都需要合作存档。合作存档是模组复制的存档副本。'
            ..'模组从不写入你自己的存档文件，并会在首次复制前备份它们。\n在主菜单中选择合作（使用副本）'
            ..'或单人（使用你自己的存档）。'},
        {title='共享世界',
         body='在同一地图上，普通敌人的生命条由你们两人共享，并在两边屏幕上同时死亡。它们在两边游戏中位于同一位置，并攻击最后击中它们的人。首领共享生命和阶段。\n默认情况下，只要你参与交战或在30米内，击杀就算你的。\n'
            ..'房主观看过场动画时，加入者的游戏会等待。共享任务和队友救起默认开启，可在SBO菜单的“设置”标签页中关闭。'},
        {title='暗夜行动',
         body='暗夜行动是Shift Up在发售前删减的波次生存模式。一次行动有五个限时波次。房主在房间中发起行动时，'
            ..'你们共享计时和得分。行动获得的点数可以购买物品。\n在合作存档中，于控制台（F10或~）输入：\nsbo '
            ..'nightop start：开始一次行动\nsbo nightop shop：打开商店界面\n'
            ..'sbo nightop buy：列出物品\nsbo nightop buy <n>：购买第n件物品\nsbo '
            ..'challenge：评级挑战'},
        {title='Doro竞速',
         body='在Doro竞速中，两名EVE都会变成Doro。先录制赛道，再在赛道上比赛：\nsbo race record <name>：开始录制\n'
            ..'F9：在你所站的位置设置检查点\nsbo race save：保存赛道\nsbo race start <name>：开始比赛（合作存档）\n'
            ..'倒计时结束后比赛开始。“出发！”之后，Doro像汽车一样操控，并随时间加速。按R2或B键漂移。'
            ..'高速急转也会漂移。比赛结束时显示排名。'},
        {title='Leviathan与自由镜头',
         body='Leviathan是被游戏删减的Naytiba。在合作存档中，sbo leviathan show会把它放在你面前，'
            ..'并开启用于拍摄的自由镜头。sbo leviathan off会移除两者。\nW A S D或Z Q S D：飞行\n空格键或E：上升\n'
            ..'Ctrl或C：下降\nShift：加速\n鼠标：环顾四周'},
        {title='设置',
         body='SBO菜单的“设置”标签页可设置按键、队友HUD、谁可以加入、合作存档、战斗规则，以及菜单的大小和音效。这些值保存在sbo-settings.txt中。\n'
            ..'将“菜单语言”设为“English”即可用英文显示模组。'},
        {title='帮助',
         body='可在Discord提问或寻找在线游戏队友：discord.gg/tvFApEEVfj\n报告错误时，请先关闭游戏，'
            ..'并在再次启动前发送sbo-report.txt、sbo-link.log和UE4SS.log。\nMother Sphere插画：timediffer24。'},
    },
    next='下一页',back='上一页',close='关闭',never='不再显示',page='第%d页，共%d页',row='指南',
}
G['zh-Hant']={
    pages={
        {title='歡迎來到Stellar Blade Online',
         body='Stellar Blade Online（SBO）是一個透過Steam與他人一起玩的模組。\n'
            ..'合作：好友的EVE在你的合作存檔中加入你的故事，規則由主機決定。目前一個合作房間最多4名玩家。\n線上：主'
            ..'選單的「線上」會登入SBO伺服器，那裡的所有規則由伺服器決定。線上模式仍在開發中。\n隨時可從SBO選單的「'
            ..'說明」分頁（F5）再次開啟本指南。'},
        {title='合作房間',
         body='在遊戲世界中按F5會在「線上」分頁開啟SBO選單。按住F1（控制器請長按D-pad Right）開啟功能輪盤。在「線上」分頁，「建立房間」會開啟設定畫面：選擇「誰可以加入」和房間規則，再選「開始」。「尋找房間」會'
            ..'列出你可以加入的房間。\n選擇「邀請」時，把「複製我的代碼」取得的7字元代碼傳給對方。不是你Steam好友的人要等你接受。\nF6：狀態\nF8：離開房間\nEnter：聊天'
            ..'（控制器請按住LB再按D-pad Left，或在功能輪盤中選擇「聊天」）'
            ..'\n在營地的電話亭，F5會在「線上」分頁開啟合作線路。'
            ..'使用手把時，R2開啟電話，再按R2開啟合作線路。'},
        {title='合作存檔',
         body='共享敵人、共享任務、夜間行動、Doro競速和Leviathan都使用合作存檔。合作存檔是模組製作的存檔複本。'
            ..'模組絕不會寫入你自己的存檔檔案，並會在第一次轉換前先備份。\n在主選單可選擇合作（複本）'
            ..'或單人（自己的存檔）。'},
        {title='共享的世界',
         body='在同一張地圖上，一般敵人只有一條你們共用的生命值條，並在雙方畫面同時死亡。敵人在雙方遊戲中站在同一位置，並追擊最後打中它的人。頭目共享生命值與階段。\n'
            ..'預設情況下，只要你與敵人交戰過或在30公尺內，擊殺就會算你一份。\n主機觀看過場動畫時，加入者的遊戲會等待。預設會開啟共享任務，隊友也能救起你。兩者都可在SBO選單的「設定」分頁中關閉。'},
        {title='夜間行動',
         body='夜間行動是Shift Up在發售前刪除的波次生存模式。一場行動有五個限時波次。在房間中由主機發起時，'
            ..'你們共享計時與得分。行動獲得的點數可用來購買道具。\n在合作存檔中，於主控台（F10或~）輸入：\nsbo '
            ..'nightop start：開始一場行動\nsbo nightop shop：打開商店介面\n'
            ..'sbo nightop buy：列出道具\nsbo nightop buy <n>：購買第n項道具\nsbo '
            ..'challenge：有評分的挑戰'},
        {title='Doro競速',
         body='在Doro競速中，兩位EVE都會變成Doro。先錄製賽道，再在賽道上比賽：\nsbo race record <name>：'
            ..'開始錄製\nF9：在你站的位置設置檢查點\nsbo race save：儲存賽道\nsbo race start <name>：'
            ..'開始比賽（合作存檔）\n比賽在倒數後開始。「出發！」之後，Doro會像汽車一樣操控，並隨時間加速。'
            ..'R2或B鍵可甩尾。高速時大幅轉向也會甩尾。結束時會顯示名次。'},
        {title='Leviathan與自由鏡頭',
         body='Leviathan是從遊戲中刪除的Naytiba。在合作存檔中，sbo leviathan show會把它放在你面前，'
            ..'並開啟用於拍攝的自由鏡頭。sbo leviathan off會將兩者移除。\nW A S D或Z Q S D：飛行\nSpace或E：'
            ..'上升\nCtrl或C：下降\nShift：加速\n滑鼠：環顧四周'},
        {title='設定',
         body='SBO選單的「設定」分頁可設定按鍵、隊友介面、誰可以加入、合作存檔、戰鬥規則，以及選單的大小與音效。設定值會存入sbo-settings.txt。\n'
            ..'將「選單語言」設為「English」，模組就會以英文顯示。'},
        {title='說明',
         body='有問題或想找線上遊戲隊友，請到Discord：discord.gg/tvFApEEVfj\n要回報錯誤，請先關閉遊戲。再次啟動前，'
            ..'請傳送sbo-report.txt、sbo-link.log和UE4SS.log。\nMother Sphere插圖：timediffer24。'},
    },
    next='下一頁',back='上一頁',close='關閉',never='不再顯示',page='第%d頁，共%d頁',row='指南',
}
local culture=require('ui.text.culture').culture
-- A table and the tables in it read G.en's word for a key they lack.
local function fallback(t,en)
    for k,v in pairs(t) do if type(v)=='table' and type(en[k])=='table' then fallback(v,en[k]) end end
    return setmetatable(t,{__index=en})
end
-- The words for the game's culture (nil when unread) and ui_language.
function G.pick(name,setting)
    local t=setting~='english' and G[culture(name)] or G.en
    if t~=G.en and not getmetatable(t) then fallback(t,G.en) end
    return t
end
return G
