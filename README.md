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
- Тестами, которые охватывают все основные функциональные возможности

## Быстрый старт 🚀

### Предварительные требования

- OS: Linux (рекомендуется Ubuntu 20.04+)
- Docker 20.10+
- Установленный Erlang/OTP 21+
- Для production: кластер серверов с статическими IP

### Настройка окружения

- В env на каждом узле:
```bash
NODE_IP=                                            # ip вашей машины
NODE_NAME=                                          # имя вашего узла (atom)
ERLANG_COOKIE=                                      # cookie для узлов (atom), у всех узлов должен быть одинаковым!
MASTER_NODE=                                        # адрес главного узла, указывайте в одинарных ковычках ''
OTHER_NODES=                                        # резервные узлы, указывайте в одинарных ковычках каждый узел ''
SYNC_NODES=                                         # все подключенные узлы, кроме вашего главного узла

# Внимательно проверьте, что значения в этих полях совпадают на всех узлах, чтобы избежать ошибок!
ERLANG_COOKIE
MASTER_NODE
OTHER_NODES
SYNC_NODES

# пример правильной конфигурации:

NODE_IP=172.17.0.1
NODE_NAME=sip1
ERLANG_COOKIE=sip
MASTER_NODE='sip1@172.17.0.1'
OTHER_NODES='sip2@172.17.0.2', 'sip3@172.17.0.3'
SYNC_NODES='sip2@172.17.0.2', 'sip3@172.17.0.3'
```
- По окончанию настройки переименуйте из env в .env


### Настройте параметры голосования в priv/voting_config.json:

- Пример правильной конфигурации:
```json
{
  "vote_options": ["Msk", "Nsk", "Spb", "Ekt"],
  "participant_mask": "4805",
  "report_file": "/app/voting_report.txt"
}
```

### Настройте фаервол на каждой машине для корректного соединения erlang узлов:
```bash
sudo ufw allow 4369/tcp
sudo ufw allow 9000:9100/tcp
sudo ufw allow 5060/tcp
sudo ufw allow 5060/udp
```
## Запуск системы 🚀

- В директории проекта:
```bash
make build        # сборка docker образа (единожды)
make container    # запуск контейнера
make config       # инициализация конфигурации (внутри контейнера)
make shell        # запуск erlang оболочки (внутри контейнера)
```
- Запуск тестов
```bash
rebar3 eunit
```

### Eshell
```erlang
%% Перед запуском убедитесь, что запустили оболочки на всех узлах кластера и они подключены между собой

1. nodes().                     %% проверить подключенные узлы
2. sip_voting_db:install().     %% инициализировать БД (выполнять на master-узле)
3. sip_voting_app:start().      %% запуск приложения

%% В случае падении одного из узлов

sip_voting_app:restart().       %% перезапустить приложение (при восстановлении узла)

%% Если необходимо удалить базу данных на узле для повторной установки

mnesia:delete_schema([node() | nodes()]).

%% Проверить базу данных

mnesia:system_info().
```

## Работа с SIP Voting System - Команды для тестирования

### Регистрация клиентов 📝
```erlang
%% Регистрация первого клиента (замените на свой ip):
sip_voting_client:register_user(sip_voting_client_1, "sip:172.17.0.1:5060").

%% Регистрация второго клиента (замените на свой ip):
sip_voting_client:register_user(sip_voting_client_2, "sip:172.17.0.1:5060").
```

### Тестирование голосования 🗳️
```erlang
%% Валидный голос от клиента 1 (замените на свой ip):
sip_voting_client:send_vote(sip_voting_client_1, "sip:172.17.0.1:5060", "4805#Nsk", [{get_meta, [<<"status">>, <<"error">>]}]).

%% Валидный голос от клиента 2 (замените на свой ip):
sip_voting_client:send_vote(sip_voting_client_2, "sip:172.17.0.1:5060", "4805#Msk", [{get_meta, [<<"status">>, <<"error">>]}]).

%% Повторный голос от sip_voting_client_2 (замените на свой ip):
sip_voting_client:send_vote(sip_voting_client_2, "sip:172.17.0.1:5060", "4805#Spb", [{get_meta, [<<"error">>]}]).

%% Невалидный голос от sip_voting_client_2 (замените на свой ip):
sip_voting_client:send_vote(sip_voting_client_2, "sip:172.17.0.1:5060", "4805#Invalid", [{get_meta, [<<"error">>]}]).

%% Невалидный ID от sip_voting_client_2 (замените на свой ip):
sip_voting_client:send_vote(sip_voting_client_2, "sip:172.17.0.1:5060", "5807#Nsk", [{get_meta, [<<"error">>]}]).

%% Пустое сообщение от sip_voting_client_2:
sip_voting_client:send_vote(sip_voting_client_1, "sip:172.17.0.1:5060", "", [{get_meta, [<<"status">>, <<"error">>]}]).
```

### Работа с отчетами 📊
```erlang
sip_voting_db:get_all_voters().                     % Получить список голосовавших
sip_voting_db:get_all_errors().                     % Получить список ошибок
sip_voting_db:get_all_votes().                      % Получить список голосов
sip_voting_db:get_error_count(Code).                % Получить количество определенной ошибки 400 | 403 | 404 | 483 | 500
sip_voting_db:get_vote_count(Option).               % Получить количество определенного вариант голоса
sip_voting_db:get_vote(User_id).                    % Получить вариант который выбрал голосовавший

%% Генерация файла с результатами голосования:
sip_voting_server:write_report().

%% Проверка файла отчета (внутри контейнера):
cat /app/voting_report.txt

%% Обращение к хэндлерам сервера:
gen_server:call(sip_voting_server, get_results).    % Получить результаты голосования в консоли и в виде файла
gen_server:call(sip_voting_server, clear_data).     % Очистить базу данных
```