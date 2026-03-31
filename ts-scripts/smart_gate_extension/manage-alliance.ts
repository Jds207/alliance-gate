import "dotenv/config";
import { Transaction } from "@mysten/sui/transactions";
import { getEnvConfig, handleError, hydrateWorldConfig, initializeContext } from "../utils/helper";
import { resolveSmartGateExtensionIds } from "./extension-ids";
import { MODULE } from "./modules";

async function main() {
    console.log("============= Manage Alliance Tribes ==============\n");
    try {
        const env = getEnvConfig();
        const ctx = initializeContext(env.network, env.adminExportedKey);
        const { client, keypair, address } = ctx;
        await hydrateWorldConfig(ctx);

        const { builderPackageId, adminCapId, extensionConfigId } =
            await resolveSmartGateExtensionIds(client, address);

        const action = process.argv[2] || "add";
        const tribeId = parseInt(process.argv[3] || "400", 10);

        const tx = new Transaction();

        if (action === "add") {
            tx.moveCall({
                target: `${builderPackageId}::${MODULE.ALLIANCE_PERMIT}::add_tribe`,
                arguments: [
                    tx.object(extensionConfigId),
                    tx.object(adminCapId),
                    tx.pure.u32(tribeId),
                ],
            });
            console.log(`Adding tribe ${tribeId} to alliance...`);
        } else if (action === "remove") {
            tx.moveCall({
                target: `${builderPackageId}::${MODULE.ALLIANCE_PERMIT}::remove_tribe`,
                arguments: [
                    tx.object(extensionConfigId),
                    tx.object(adminCapId),
                    tx.pure.u32(tribeId),
                ],
            });
            console.log(`Removing tribe ${tribeId} from alliance...`);
        } else {
            console.error("Usage: manage-alliance <add|remove> <tribe_id>");
            process.exit(1);
        }

        const result = await client.signAndExecuteTransaction({
            transaction: tx,
            signer: keypair,
            options: { showEffects: true, showObjectChanges: true },
        });

        console.log("Done!");
        console.log("Transaction digest:", result.digest);
    } catch (error) {
        handleError(error);
    }
}

main();
