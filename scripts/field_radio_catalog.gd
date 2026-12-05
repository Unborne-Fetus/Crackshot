extends RefCounted
## Vector Velocity recordings from the existing, user-authorized game repository.
## Generated and audited by tools/audit_vector_radio.py. No audio in the game pack.

const REVISION := "949ed6ea6d87ee4472a761496ed311498a81e5fc"
const SOURCE := "https://raw.githubusercontent.com/Unborne-Fetus/Cracked/"+REVISION+"/audio/levels/"
const MAX_BYTES := 13*1024*1024

const TRACKS: Array[Array] = [
	["Viva Las Vegas", "Elvis Presley", "Viva_Las_Vegas.mp3", 3213908, "458c7a76146ce9a56569bbaeb4d8c0fb4cd29faff4e7c75edd2cbb843062cc9c"],
	["Don't Stop Me Now", "Queen", "dontstopmenow.mp3", 5921841, "61fe7b17e2fbbfd4905916ed06c363f287a1612dfce9473860efd142faf07442"],
	["War", "Edwin Starr", "war.mp3", 6183570, "d4ca012d2c91cac8124b59818c755723bb724bc76538e4b87e5ba175344d035d"],
	["Starman", "David Bowie", "starman.mp3.mp3", 7575144, "0fd5d5fccbc866ecd823c47e588a40caf0191ffaaddfab4f4d48e533bac59070"],
	["She's a Lady", "Tom Jones", "shes_a_lady.mp3.mp3", 5383573, "73d99e4444f703133d8d7c16e279533c485a70afb6f68c9676907ce0e2d1f5f5"],
	["Fame", "Irene Cara", "Fame.mp3", 12644460, "a25ed584816cf083b5c6f29aa722c1d6b8452086b33b8754bd8f52f3fd56dcd6"],
	["Magic Party", "Eddie Johns", "magic_party.mp3.mp3", 7294490, "4b88981ef6ee7f6f0d70142a1c9eeba3b27e639dd36bb47e90d0448537a4d574"],
	["More Spell on You", "Eddie Johns", "more_spell_on_you.mp3.mp3", 9585314, "804afcd90ceeb82de04009f48fa486538cadd7cc6d174b25e94b2835ce8a6a1e"],
	["Burning Love", "Elvis Presley", "Burning_Love_EPiC_Version.mp3", 4522111, "251d989ba331d6bc84affec20107d6f7a20c978598cc8fafd72829f8b74cb9d3"],
	["It's Raining Men", "The Weather Girls", "Its_Raining_Men.mp3", 7489292, "ec2eacef311033a09aa2f1df0c45fd58ee9fdc46978bf52506610b6eaee88106"],
	["Move On Up", "Curtis Mayfield", "Move_On_Up.mp3", 6633173, "59ed38dd5e32268c7e7fde3f9f85b50bfe694e5538d1fce2c6490b3cd077f655"],
	["Rock and Roll All Nite", "KISS", "Rock_And_Roll_All_Nite_2025_Remaster.mp3", 6714692, "63341e3715ebb2e6aac4ab453e3c1b229aa5aee86ba26b11b60c94474481f580"],
	["Thunderstruck", "AC/DC", "thunderstruck.mp3", 8653801, "e4f0bd3a51eaec36f0455e08f4ab84801d3b52aed78ab7c7f450bea8495a37e8"],
	["King of Rock and Roll", "Little Richard", "kingofrockandroll.mp3", 5495257, "04fab91f971c12f9802bc0d0ab33a54ebefbf3042916cfda1eab4a104b34ecf2"],
	["Kickstart My Heart", "Mötley Crüe", "kickstartmyheart.mp3", 8169906, "a4fdc90bcd650bc41406ee1c381f63b8c2c2ca7a732245162867f43f5e216ec2"],
	["Great Balls of Fire", "Jerry Lee Lewis", "Great_Balls_Of_Fire.mp3", 3452708, "436ca929949a7bb6315dcd93f3d36e8c33e7c95eda8bb7cc7ee651e15d2b4b91"],
	["Can't Stop the Music", "Village People", "Can't Stop The Music (From _Can't Stop The Music_ Soundtrack).mp3", 7275182, "de21f7703ecccec35ccaff9b5f9924598d8540198e9a72a86a46ebda7fbf04ff"],
	["Keep Yourself Alive", "Queen", "Keep_Yourself_Alive.mp3", 9106445, "f4f6885b6f189469d249b379a836e3062938d1046e660c6571deabd8a9fe2e74"],
	["Cum On Feel the Noize", "Quiet Riot", "Quiet_Riot_-_Cum_On_Feel_The_Noize_HQ.mp3", 6359156, "f72fb7bb45b40a7363987287bcbf76e84b152dd3e6c34b7faa3da10e5e7b948f"],
	["Old Time Rock and Roll", "Bob Seger & the Silver Bullet Band", "Old Time Rock & Roll 4.mp3", 4321756, "d725f541f636f7d96ff4b2bb661c44e81d966bf65961ffab4f386c2bd3fb9bf6"],
	["Sexbomb", "Tom Jones & Mousse T.", "Sexbomb 4.mp3", 4559991, "f95b8828ab196efc464295d7541b23db0b3a01ac5ec282eca15f94c488ef2315"],
	["YMCA", "Village People", "Y.M.C.A..mp3", 6081289, "891f770006fd61eb3541e51243b1bbfa0f1f86e9333f350d92645e5bfc48e795"],
]

static func track_url(index: int) -> String:
	return SOURCE + str(TRACKS[index][2]).uri_encode()
