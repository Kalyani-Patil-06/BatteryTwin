import 'package:batterytwin/core/data/greenhub_priors.dart';
import 'package:batterytwin/core/models/mission_contract.dart';
import 'package:batterytwin/core/models/telemetry_sample.dart';
import 'package:batterytwin/core/twin/monte_carlo_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('MonteCarloEngine widens uncertainty when hardware current is absent', () {
    final fp = GreenHubPriors.defaultPrior();
    final contract = MissionContract.hackathonDemo();

    final withHw = MonteCarloEngine.simulate(
      startingSoc: 48,
      contract: contract,
      fingerprint: fp,
      networkType: NetworkKind.cellular4g,
      ambientTempC: 31,
      usedHardwareCurrent: true,
      rollouts: 400,
    );

    final withoutHw = MonteCarloEngine.simulate(
      startingSoc: 48,
      contract: contract,
      fingerprint: fp,
      networkType: NetworkKind.cellular4g,
      ambientTempC: 31,
      usedHardwareCurrent: false,
      rollouts: 400,
    );

    final hwSpread = withHw.p90EndSoc - withHw.p10EndSoc;
    final noHwSpread = withoutHw.p90EndSoc - withoutHw.p10EndSoc;
    expect(noHwSpread, greaterThan(hwSpread));
  });

  test('Low starting SOC triggers non-zero voltage shutdown cutoff in unmanaged run', () {
    final fp = GreenHubPriors.defaultPrior();
    final contract = MissionContract.hackathonDemo();

    final lowRun = MonteCarloEngine.simulate(
      startingSoc: 22,
      contract: contract,
      fingerprint: fp,
      networkType: NetworkKind.cellular5g,
      ambientTempC: 35,
      usedHardwareCurrent: true,
      policyMode: PolicyMode.unmanaged,
      rollouts: 300,
    );

    expect(lowRun.shutdownEventsCount, greaterThan(150));
    expect(lowRun.successProbability, lessThan(0.25));
  });
}
