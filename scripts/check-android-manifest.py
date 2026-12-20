"""The example's merged manifest opens its redirect in pontive-android's
redirect activity (pontive-spec 64 D13): the scheme the app sets as the
`pontiveRedirectScheme` placeholder, on host `auth`."""

import glob
import sys
import xml.etree.ElementTree as ET

A = "{http://schemas.android.com/apk/res/android}"
want = sys.argv[1]
paths = glob.glob("example/build/app/intermediates/merged_manifest/debug/**/AndroidManifest.xml", recursive=True)
assert paths, "no merged manifest: build the example first"
root = ET.parse(paths[0]).getroot()
found = [
    f"{d.get(A + 'scheme')}://{d.get(A + 'host')}"
    for activity in root.iter("activity")
    if activity.get(A + "name") == "com.pontive.android.RedirectActivity" and activity.get(A + "exported") == "true"
    for d in activity.iter("data")
]
print("The redirect activity opens:", ", ".join(found))
assert want in found, f"{want} is not among them"
