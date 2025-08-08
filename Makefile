-include .env  #include environment variables from .env file

.PHONY: all test deploy install  #don't see these as files, rather as commands

build:; forge build

test:; forge test 

install:
		forge install cyfrin/foundry-devops@0.2.2 && \
		forge install smartcontractkit/chainlink-brownie-contracts@1.1.1 && \
		forge install foundry-rs/forge-std && \
		forge install transmissions11/solmate@v6
