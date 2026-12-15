#!/usr/bin/env python3
"""Validate release metadata without changing a signed appcast or reading secrets.

Signature presence is only structural here. release.sh must additionally run
CryptoKit for the archive and Sparkle sign_update for both archive and feed.
"""

import argparse
import base64
import binascii
from pathlib import Path, PurePosixPath
import plistlib
import sys
from urllib.parse import urlsplit
import xml.etree.ElementTree as ET
import zipfile


SPARKLE_NAMESPACE = "http://www.andymatuschak.org/xml-namespaces/sparkle"
SPARKLE = "{" + SPARKLE_NAMESPACE + "}"
BUNDLE_IDENTIFIER = "local.workflows.browser"
APP_NAME = "Workflow Browser.app"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def canonical_base64(value, expected_length):
    try:
        decoded = base64.b64decode(value, validate=True)
    except (binascii.Error, ValueError):
        return False
    return len(decoded) == expected_length and base64.b64encode(decoded).decode("ascii") == value


def require_https(url):
    parts = urlsplit(url)
    require(parts.scheme == "https" and parts.hostname is not None, "Se requiere una URL HTTPS absoluta.")
    require(parts.username is None and parts.password is None and not parts.fragment, "La URL no puede contener credenciales ni fragmentos.")


def validate_app(args):
    require(canonical_base64(args.public_key, 32), "La clave pública no es Ed25519 base64 canónica.")
    require_https(args.feed_url)
    info_path = args.app / "Contents" / "Info.plist"
    with info_path.open("rb") as source:
        info = plistlib.load(source)
    expected = {
        "CFBundleIdentifier": BUNDLE_IDENTIFIER,
        "CFBundleExecutable": "WorkflowsBrowser",
        "CFBundleName": "Workflow Browser",
        "CFBundleVersion": args.build,
        "CFBundleShortVersionString": args.version,
        "SUPublicEDKey": args.public_key,
        "SUFeedURL": args.feed_url,
    }
    for key, value in expected.items():
        require(info.get(key) == value, "El bundle no coincide con el valor esperado de " + key + ".")
    for key in ["SURequireSignedFeed", "SUVerifyUpdateBeforeExtraction", "SURequireFeedBundleIdentifier"]:
        require(info.get(key) is True, key + " debe estar activado.")
    require(info.get("SUAllowsPackageUpdates") is False, "La distribución no debe admitir actualizaciones de paquetes.")
    require(type(info.get("SUSignedFeedFailureExpirationInterval")) is int and info["SUSignedFeedFailureExpirationInterval"] == 0,
            "La verificación del feed no debe expirar.")
    require(info.get("LSMinimumSystemVersion") == "14.0", "El mínimo de macOS debe conservarse en 14.0.")
    return info


def one_child(parent, name):
    found = parent.findall(name)
    require(len(found) == 1, "El appcast requiere exactamente un elemento " + name.split("}")[-1] + ".")
    return found[0]


def version_value(item, enclosure, field, expected):
    elements = item.findall(SPARKLE + field)
    require(len(elements) <= 1, "Campo de versión repetido en el appcast.")
    values = [(element.text or "").strip() for element in elements]
    if SPARKLE + field in enclosure.attrib:
        values.append(enclosure.attrib[SPARKLE + field])
    require(values and all(value == expected for value in values), "El appcast no coincide con " + field + ".")


def validate_feed(args, app_info):
    require_https(args.download_url)
    require(args.archive.name == "Workflow-Browser-" + args.build + "-arm64.zip", "Nombre de archivo de distribución inesperado.")
    data = args.appcast.read_bytes()
    require(b"<!DOCTYPE" not in data.upper() and b"<!ENTITY" not in data.upper(), "No se admiten DTD ni entidades en el appcast.")
    root = ET.fromstring(data)
    require(root.tag == "rss", "El appcast debe tener una raíz RSS.")
    channel = one_child(root, "channel")
    identifier = one_child(channel, SPARKLE + "bundleIdentifier")
    require((identifier.text or "").strip() == BUNDLE_IDENTIFIER, "El feed no pertenece a este bundle.")
    item = one_child(channel, "item")
    enclosure = one_child(item, "enclosure")
    version_value(item, enclosure, "version", args.build)
    version_value(item, enclosure, "shortVersionString", args.version)
    require((one_child(item, SPARKLE + "minimumSystemVersion").text or "").strip() == "14.0", "El mínimo de macOS del feed no coincide.")
    require((one_child(item, SPARKLE + "hardwareRequirements").text or "").strip() == "arm64", "El feed debe exigir arm64 para este archivo.")
    require(enclosure.get("url") == args.download_url, "La URL del archivo no coincide con la release esperada.")
    require(enclosure.get("length") == str(args.archive.stat().st_size), "El tamaño declarado no coincide con el ZIP.")
    require(enclosure.get("type") == "application/octet-stream", "Tipo de archivo inesperado en el appcast.")
    signature = enclosure.get(SPARKLE + "edSignature", "")
    require(canonical_base64(signature, 64), "El archivo necesita una firma Ed25519 válida en formato base64.")

    with zipfile.ZipFile(args.archive) as archive:
        names = archive.namelist()
        require(len(names) == len(set(names)), "El ZIP contiene entradas duplicadas.")
        for name in names:
            parts = PurePosixPath(name)
            require(not parts.is_absolute() and ".." not in parts.parts, "Ruta no válida dentro del ZIP.")
            require(name == APP_NAME + "/" or name.startswith(APP_NAME + "/") or name.startswith("__MACOSX/"),
                    "El ZIP debe contener solo la aplicación y sus metadatos de archivo.")
        archived_info = plistlib.loads(archive.read(APP_NAME + "/Contents/Info.plist"))
        require(archived_info == app_info, "El Info.plist archivado no coincide con la aplicación validada.")
    return signature


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--app", type=Path, required=True)
    parser.add_argument("--version", required=True)
    parser.add_argument("--build", required=True)
    parser.add_argument("--public-key", required=True)
    parser.add_argument("--feed-url", required=True)
    parser.add_argument("--appcast", type=Path)
    parser.add_argument("--archive", type=Path)
    parser.add_argument("--download-url")
    args = parser.parse_args()
    try:
        info = validate_app(args)
        archive_arguments = [args.appcast, args.archive, args.download_url]
        require(all(archive_arguments) or not any(archive_arguments), "Appcast, archivo y URL de descarga deben proporcionarse juntos.")
        if all(archive_arguments):
            # Public signature only: release.sh consumes this exact value.
            print(validate_feed(args, info))
        else:
            print("Metadatos y clave pública del bundle validados.")
    except (OSError, ValueError, KeyError, ET.ParseError, zipfile.BadZipFile, plistlib.InvalidFileException) as error:
        print("Error de validación: " + str(error), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
