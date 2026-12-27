import CryptoKit
import Foundation

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("\(message)\n".utf8))
    exit(1)
}

func privateKey() -> Curve25519.Signing.PrivateKey {
    guard let encoded = ProcessInfo.processInfo.environment["WATTMAC_UPDATE_PRIVATE_KEY"],
          let bytes = Data(base64Encoded: encoded), bytes.count == 32, bytes.base64EncodedString() == encoded,
          let key = try? Curve25519.Signing.PrivateKey(rawRepresentation: bytes) else {
        fail("WATTMAC_UPDATE_PRIVATE_KEY must be a base64-encoded 32-byte Ed25519 private key.")
    }
    return key
}

let arguments = Array(CommandLine.arguments.dropFirst())
switch arguments {
case ["generate"]:
    print(Curve25519.Signing.PrivateKey().rawRepresentation.base64EncodedString(), terminator: "")
case ["public-key"]:
    print(privateKey().publicKey.rawRepresentation.base64EncodedString())
case _ where arguments.count == 2 && arguments[0] == "sign":
    let key = privateKey()
    do {
        let archive = try Data(contentsOf: URL(fileURLWithPath: arguments[1]), options: .mappedIfSafe)
        let signature = try key.signature(for: archive)
        guard key.publicKey.isValidSignature(signature, for: archive) else {
            fail("Update signature verification failed.")
        }
        print(signature.base64EncodedString(), terminator: "")
    } catch {
        fail("Cannot read or sign the update archive.")
    }
default:
    fail("Usage: swift Scripts/SignUpdate.swift generate | public-key | sign <path.zip>")
}
