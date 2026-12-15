#!/usr/bin/env swift
// CryptoKit checks the key configured in the app, independently of Sparkle's
// signing tool. The feed itself is verified by Sparkle's sign_update tool.
import Foundation
import CryptoKit

func stop(_ message: String) -> Never {
    FileHandle.standardError.write(Data(("Error: " + message + "\n").utf8))
    exit(1)
}

func decodeBase64(_ value: String, bytes: Int, label: String) -> Data {
    guard let decoded = Data(base64Encoded: value), decoded.count == bytes,
          decoded.base64EncodedString() == value else {
        stop("Formato inválido de " + label + ".")
    }
    return decoded
}

let arguments = Array(CommandLine.arguments.dropFirst())
guard let mode = arguments.first else {
    stop("Uso: verify-update.swift key <archivo-privado> <pública> | archive <archivo> <pública> <firma>")
}

do {
    switch mode {
    case "key":
        guard arguments.count == 3 else { stop("La comprobación de clave necesita archivo privado y clave pública.") }
        let publicKey = decodeBase64(arguments[2], bytes: 32, label: "la clave pública")
        let raw = try String(contentsOfFile: arguments[1], encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let secret = Data(base64Encoded: raw), secret.base64EncodedString() == raw else {
            stop("La clave privada debe usar el formato base64 exportado por generate_keys.")
        }
        let actualPublicKey: Data
        if secret.count == 32 {
            actualPublicKey = try Curve25519.Signing.PrivateKey(rawRepresentation: secret).publicKey.rawRepresentation
        } else if secret.count == 96 {
            // Sparkle's legacy export stores its expanded private key followed
            // by the public key. Archive verification below also proves that
            // this public key actually verifies the resulting signature.
            actualPublicKey = Data(secret.suffix(32))
        } else {
            stop("La clave privada no tiene un formato admitido por Sparkle 2.11.")
        }
        guard actualPublicKey == publicKey else {
            stop("La clave privada no corresponde a la pública configurada. No se firmará la actualización.")
        }
        print("Clave EdDSA vinculada a la pública configurada.")
    case "archive":
        guard arguments.count == 4 else { stop("La verificación del archivo necesita archivo, pública y firma.") }
        let keyData = decodeBase64(arguments[2], bytes: 32, label: "la clave pública")
        let signature = decodeBase64(arguments[3], bytes: 64, label: "la firma")
        let publicKey = try Curve25519.Signing.PublicKey(rawRepresentation: keyData)
        let contents = try Data(contentsOf: URL(fileURLWithPath: arguments[1]), options: .mappedIfSafe)
        guard publicKey.isValidSignature(signature, for: contents) else {
            stop("La firma del archivo no se valida con la clave pública de la aplicación.")
        }
        print("Firma Ed25519 del archivo verificada con CryptoKit y la pública configurada.")
    default:
        stop("Modo de verificación desconocido.")
    }
} catch {
    // Never include key material, argument values, or file contents in errors.
    stop("No se pudo leer el archivo o completar la verificación criptográfica.")
}
