# Clean-room development

We use a white-room process to keep the implementation independent.

1. An observer interacts with a legitimately installed copy through its normal user interface. The observer records the initial conditions, actions, and observable results in their own words. Include the environment when it affects the result.
2. An implementer works from those written observations, public platform and file format interfaces, and original design choices. Keep observations and implementation separate. Identify intentional Mac adaptations.
3. A tester recreates the actions using original sample images and checks the result in each guest. Note differences rather than assuming parity.

Do not inspect or submit disassembly, application internals, extracted resources, original artwork, proprietary source, translations of that source, screenshots of the reference application, guest disks, or installation media. Use original artwork or system-provided controls and symbols at runtime. Keep VM configuration, credentials, and host paths outside Git.

When reporting a discrepancy, describe what you did, the expected result, what Paint4Mac did, and which guest and build you used. If a detail has not been observed, label it as a hypothesis.

## Changelog

For a user-visible change, add a short bullet under `Unreleased` in [CHANGELOG.md](CHANGELOG.md). Group changes under Added, Changed or Fixed, and describe the effect on someone using Paint4Mac. Keep existing release entries intact. Follow [the release checklist](Documentation/Releasing.md) when preparing a version.
