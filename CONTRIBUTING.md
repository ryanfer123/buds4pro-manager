# Help bring MyBuds to more earbuds

## Test a model

[Volunteer or share a test result on GitHub](https://github.com/ryanfer123/samsungbuds-manager/issues/new?template=model-test.md). You can also join an [existing model discussion](https://github.com/ryanfer123/samsungbuds-manager/issues).

- **Galaxy Buds3 and Buds3 Pro** need separate implementations. The current release cannot control them. Tell us which pair you have and whether you can test a future build. You can volunteer without installing anything.
- **Galaxy Buds4** starts in battery-only mode. Pair in macOS Bluetooth settings and open MyBuds. Check whether each battery reading matches the Galaxy phone. Take one bud out, put it back and check whether charging updates. Reconnect once. You can leave Try controls off.
- **Galaxy Buds4 Pro** owners can check that existing controls still work after changes. If you change a setting, note its original value and restore it afterwards.

GitHub issues are public. Include only the model, software versions, steps and results. Leave out Bluetooth names and addresses, serial numbers, raw logs and personal images.

## Contribute code

1. [Fork MyBuds](https://github.com/ryanfer123/samsungbuds-manager/fork), create a branch and [build the app](README.md#build-and-open).
2. Keep changes focused on one model or behavior. Start new models with read-only identification and status. Keep controls unavailable until the model and supported commands can be confirmed. Use synthetic samples in tests.
3. Run `bash test.sh` and `bash build.sh`. For UI changes, run `MyBuds.app/Contents/MacOS/MyBuds --preview .build/previews` and check both appearances.
4. [Open a pull request](https://github.com/ryanfer123/samsungbuds-manager/compare). Describe the change and list the hardware, app version and macOS version you tested. Distinguish live results from previews and note anything untested.

Keep APKs, vendor artwork, build products and private captures out of commits.
