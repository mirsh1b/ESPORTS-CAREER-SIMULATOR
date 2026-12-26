extends RefCounted
const ROUNDS := 600000
const ACCOUNTS := ["artem666", "demon2", "soul"]
# Embedded salted password verifiers. No plaintext or external credential file.
# This is a local access gate, not server-side authentication.
const VERIFIERS := {
	"artem666": {
		"salt": "e24632ea098177ad4e6a9196856cadbd7efa7ec0d3f5e2e0e7ebaafd4210747e",
		"verifier": "2b3be6ae576aa05068179b1d079e70bca02efe6a9e9e0e414854e3657b497db1"
	},
	"demon2": {
		"salt": "8d5ec3b8aa5e6cb88bc1ce80f4a2df4a8f9d59ba4e2f6483b7e37f7216961166",
		"verifier": "b54de932a29e28c655b358776c5f4475c20c0b6b4b9806d209a508b0720ff25f"
	},
	"soul": {
		"salt": "9887646dc46af3fabb13169591c761657d3aed119775edb3a7a8c67c2ecc1024",
		"verifier": "a3ae6f1f68a00580afce49c12f7c73aa49815dfaa1bc28dd2bc12155a6aa2a81"
	}
}

static func derive(password: String, salt: PackedByteArray) -> PackedByteArray:
	var crypto := Crypto.new()
	var key := password.to_utf8_buffer()
	var block := salt.duplicate()
	block.append_array(PackedByteArray([0,0,0,1]))
	var value := crypto.hmac_digest(HashingContext.HASH_SHA256,key,block)
	var digest := value.duplicate()
	for i in range(1, ROUNDS):
		value = crypto.hmac_digest(HashingContext.HASH_SHA256,key,value)
		for j in range(32): digest[j] = digest[j] ^ value[j]
	return digest

static func verify(account: String, password: String) -> bool:
	if not account in ACCOUNTS or password.is_empty() or password.length()>128: return false
	var entry: Dictionary = VERIFIERS[account]
	var salt := str(entry.get("salt","")).hex_decode()
	if salt.size()!=32: return false
	return matches(account,derive(password,salt))

# Both the Windows provider and the portable implementation must match the
# verifier embedded in this build. A remembered username never grants access.
static func matches(account: String, actual: PackedByteArray) -> bool:
	if not account in ACCOUNTS or actual.size()!=32: return false
	var expected := str(VERIFIERS[account].get("verifier","")).hex_decode()
	if expected.size()!=32: return false
	return Crypto.new().constant_time_compare(actual,expected)
