import "dotenv/config";
import { Transaction } from "@mysten/sui/transactions";
import { getEnvConfig, handleError, hydrateWorldConfig, initializeContext } from "../utils/helper";
import { resolveSmartGateExtensionIds } from "./extension-ids";
import { MODULE } from "./modules";

async function main() {
    console.log("============= Configure Alliance Gate ==============\n");
    try {
        const env = getEnvConfig();
        const ctx = initializeContext(env.network, env.adminExportedKey);
        const { client, keypair, address } = ctx;
        await hydrateWorldConfig(ctx);

        const { builderPackageId, adminCapId, extensionConfigId } =
            await resolveSmartGateExtensionIds(client, address);

        const tx = new Transaction();

        // Set alliance config: tribes [100, 200, 300], expiry = 1 hour
        // Tribe 100 = starter tribe from test resources
        // Tribes 200, 300 = simulated allied factions
        const tribes = [100, 200, 300];
        tx.moveCall({
            target: `${builderPackageId}::${MODULE.ALLIANCE_PERMIT}::set_alliance_config`,
            arguments: [
                tx.object(extensionConfigId),
                tx.object(adminCapId),
                tx.pure.vector("u32", tribes),
                tx.pure.u64(3600000), // 1 hour expiry
            ],
        });

        const result = await client.signAndExecuteTransaction({
            transaction: tx,
            signer: keypair,
            options: { showEffects: true, showObjectChanges: true },
        });

        console.log(`Alliance configured with tribes: [${tribes.join(", ")}]`);
        console.log("Permit expiry: 1 hour");
        console.log("Transaction digest:", result.digest);
    } catch (error) {
        handleError(error);
    }
}

main();
