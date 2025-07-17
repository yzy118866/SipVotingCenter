#!/bin/bash
docker run -it --rm \
  --name sip1 \
  --net sip_net \
  --ip 172.20.0.2 \
  -p 5060:5060 -p 5061:5061 \
  sip_voting_app