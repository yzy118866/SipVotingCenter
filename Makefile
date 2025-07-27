include .env
export $(shell sed 's/=.*//' .env)

.PHONY: build container config clean shell

build:
	docker build -t sip_voting_app .

container:
	docker run -it --rm \
	  --name ${NODE_NAME} \
	  --net host \
	  --env-file .env \
	  sip_voting_app

shell:
	erl -pa _build/default/lib/*/ebin -name ${NODE_NAME}@${NODE_IP} -setcookie ${ERLANG_COOKIE} -config config/sys

config: config/sys.config config/vm.args

config/sys.config: .env
	@mkdir -p config
	@echo "[{kernel," > $@
	@echo "  [{distributed, [{sip_voting_app, 5000, [${MASTER_NODE}, {${OTHER_NODES}}]}]}," >> $@
	@echo "   {sync_nodes_optional, [${SYNC_NODES}]}," >> $@
	@echo "   {sync_nodes_timeout, 10000}" >> $@
	@echo "  ]" >> $@
	@echo "}]." >> $@
	@echo "Generated config/sys.config"

config/vm.args: .env
	@mkdir -p config
	@echo "-name ${NODE_NAME}@${NODE_IP}" > $@
	@echo "-setcookie ${ERLANG_COOKIE}" >> $@
	@echo "Generated config/vm.args"

clean:
	rm -f config/sys.config config/vm.args