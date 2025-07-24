# SipVotingCenter 🗳️

[![Erlang/OTP](https://img.shields.io/badge/Erlang%2FOTP-25+-blue.svg)](https://www.erlang.org)

Распределенная система голосования на базе Erlang/OTP с использованием:
- NkSIP для SIP-коммуникаций
- Mnesia для распределенного хранения данных
- Lager для логирования
- Docker для контейнеризации

## Архитектура 🏗️

Система представляет собой кластер узлов Erlang с:
- Автоматическим обнаружением и подключением узлов
- Репликацией данных между узлами через Mnesia
- Отказоустойчивостью и самовосстановлением
- SIP-интерфейсом для взаимодействия
- Поддержкой VoIP-клиента Twinkle

## Быстрый старт 🚀

### Предварительные требования

- OS: Linux (рекомендуется Ubuntu 20.04+)
- Docker 20.10+
- Установленный Erlang/OTP 21+
- Для production: кластер серверов с статическими IP

### Настройка окружения

1. В env на каждом узле:

NODE_IP=                                            # ip вашей машины
NODE_NAME=                                          # имя вашего узла (atom)
ERLANG_COOKIE=                                      # cookie для узлов (atom), у всех узлов должен быть одинаковым!
MASTER_NODE=                                        # адрес главного узла, указывайте в одинарных ковычках ''
OTHER_NODES=                                        # резервные узлы, указывайте в одинарных ковычках каждый узел ''
SYNC_NODES=                                         # все подключенные узлы, кроме вашего NODE_IP

# пример правильной конфигурации:

# NODE_IP=172.20.0.2
# NODE_NAME=sip1
# ERLANG_COOKIE=sip
# MASTER_NODE='sip1@172.20.0.2'
# OTHER_NODES='sip2@172.20.0.3', 'sip3@172.20.0.4'
# SYNC_NODES='sip2@172.20.0.3', 'sip3@172.20.0.4'

По окончанию настройки переименуйте из env в .env

2. Настройте параметры голосования в priv/voting_config.json:

# пример правильной конфигурации:

{
  "vote_options": ["Msk", "Nsk", "Spb", "Ekt"],     # варианты голосования
  "participant_mask": "4805",                       # маска
  "report_file": "/app/voting_report.txt"           # путь для файла с результатами голосования (рекомендуется оставить по умолчанию)
}

3. Настройте фаервол на каждой машине для корректного соединения erlang узлов:

sudo ufw allow 4369/tcp                             # разрешить EPMD порт
sudo ufw allow 9000:9100/tcp                        # разрешить диапазон портов Erlang

## Запуск системы 🚀

В директории проекта:

1. make build        # сборка docker образа (единожды)
2. make container    # запуск контейнера
3. make config       # инициализация конфигурации (внутри контейнера)
4. make shell        # запуск erlang оболочки (внутри контейнера)

### Eshell
```erlang
%% Перед запуском убедитесь, что запустили оболочки на всех узлах кластера и они подключены между собой

1. nodes().                     %% проверить подключенные узлы
2. sip_voting_db:install().     %% инициализировать БД (выполнять на master-узле)
3. sip_voting_app:start().      %% запуск приложения

%% В случае падении одного из узлов

sip_voting_app:restart().       %% перезапустить приложение (при восстановлении узла)

```

## Работа с SIP Voting System - Команды для тестирования

### Регистрация клиентов 📝
```erlang
%% Регистрация первого клиента (замените на свой ip):
sip_voting_client:register_user(sip_voting_client_1, "sip:172.20.0.2:5060").

%% Регистрация второго клиента (замените на свой ip):
sip_voting_client:register_user(sip_voting_client_2, "sip:172.20.0.2:5060").

```

### Тестирование голосования 🗳️
```erlang
%% Валидный голос от клиента 1 (замените на свой ip):
sip_voting_client:send_vote(sip_voting_client_1, "sip:172.20.0.2:5060", "4805#Nsk", [{get_meta, [<<"status">>, <<"error">>]}]).

%% Валидный голос от клиента 2 (замените на свой ip):
sip_voting_client:send_vote(sip_voting_client_2, "sip:172.20.0.2:5060", "4805#Msk", [{get_meta, [<<"status">>, <<"error">>]}]).

%% Повторный голос от sip_voting_client_2 (замените на свой ip):
sip_voting_client:send_vote(sip_voting_client_2, "sip:172.20.0.2:5060", "4805#Spb", [{get_meta, [<<"error">>]}]).

%% Невалидный голос от sip_voting_client_2 (замените на свой ip):
sip_voting_client:send_vote(sip_voting_client_2, "sip:172.20.0.2:5060", "4805#Invalid", [{get_meta, [<<"error">>]}]).

%% Невалидный ID от sip_voting_client_2 (замените на свой ip):
sip_voting_client:send_vote(sip_voting_client_2, "sip:172.20.0.2:5060", "5807#Nsk", [{get_meta, [<<"error">>]}]).

%% Пустое сообщение от sip_voting_client_2:
{ok, 400, [{<<"error">>, [<<"Empty Message Body">>]}]}

```

### Работа с отчетами 📊
```erlang
%% Генерация файла с результатами голосования:
sip_voting_server:write_report().

%% Проверка файла отчета:
docker exec <container_id> cat /app/voting_report.txt

%% Обращение к хэндлерам сервера:
gen_server:call(sip_voting_server, get_results).
gen_server:call(sip_voting_server, clear_data).

```

# README еще не доделан до конца