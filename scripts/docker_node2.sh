#!/bin/bash
docker run -it --rm \
  --name sip2 \
  --net sip_net \
  --ip 172.20.0.3 \
  sip_voting_app