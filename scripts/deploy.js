const { ethers } = require("hardhat");

async function main() {
  const [deployer] = await ethers.getSigners();
  console.log("Deploying with account:", deployer.address);

  // 1. Deploy $STRT Token
  const StrtToken = await ethers.getContractFactory("StrtToken");
  const strtToken = await StrtToken.deploy(deployer.address);
  await strtToken.waitForDeployment();
  console.log("StrtToken deployed to:", await strtToken.getAddress());

  // 2. Deploy CatchReward
  const CatchReward = await ethers.getContractFactory("CatchReward");
  const catchReward = await CatchReward.deploy(await strtToken.getAddress(), deployer.address);
  await catchReward.waitForDeployment();
  console.log("CatchReward deployed to:", await catchReward.getAddress());

  // 3. Deploy Tournament
  const Tournament = await ethers.getContractFactory("Tournament");
  const tournament = await Tournament.deploy(await strtToken.getAddress(), deployer.address);
  await tournament.waitForDeployment();
  console.log("Tournament deployed to:", await tournament.getAddress());

  // 4. Wire CatchReward as the authorized minter
  await strtToken.setCatchRewardContract(await catchReward.getAddress());
  console.log("CatchReward set as minter on StrtToken");

  console.log("\n✅ All contracts deployed successfully!");
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
