#!/bin/bash
docker run -it --rm \
  --name sip3 \
  --net sip_net \
  --ip 172.20.0.4 \
  sip_voting_app