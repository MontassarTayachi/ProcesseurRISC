# Mini-Projet : Modélisation VHDL et Implémentation d'un Processeur RISC 16 bits

**Module** : Conception de circuits numériques  
**Filière** : 2 Ing - ISEOC

---

## Table des matières

1. [Introduction](#1-introduction)
2. [Spécifications du processeur](#2-spécifications-du-processeur)
   - 2.1 [Registres](#21-registres)
   - 2.2 [Format du mot d'instruction](#22-format-du-mot-dinstruction)
   - 2.3 [Jeu d'instructions](#23-jeu-dinstructions)
   - 2.4 [Drapeaux de statut](#24-drapeaux-de-statut)
   - 2.5 [Conditions d'exécution](#25-conditions-dexécution)
   - 2.6 [Cycle d'exécution (FSM)](#26-cycle-dexécution-fsm)
3. [Architecture du processeur](#3-architecture-du-processeur)
4. [Description des composants VHDL](#4-description-des-composants-vhdl)
   - 4.1 [Registre d'instruction (`instr_reg`)](#41-registre-dinstruction-instr_reg)
   - 4.2 [Registre de statut (`status_reg`)](#42-registre-de-statut-status_reg)
   - 4.3 [Banc de registres (`register_bank`)](#43-banc-de-registres-register_bank)
   - 4.4 [Unité Arithmétique et Logique (`alu`)](#44-unité-arithmétique-et-logique-alu)
   - 4.5 [Unité de contrôle (`control_unit`)](#45-unité-de-contrôle-control_unit)
   - 4.6 [Mémoire RAM (`ram`)](#46-mémoire-ram-ram)
   - 4.7 [Architecture globale (`processeur`)](#47-architecture-globale-processeur)
5. [Testbenches et validation](#5-testbenches-et-validation)
   - 5.1 [Testbench ALU](#51-testbench-alu)
   - 5.2 [Testbench Banc de registres](#52-testbench-banc-de-registres)
   - 5.3 [Testbench Processeur complet](#53-testbench-processeur-complet)
6. [Guide de simulation sous ModelSim](#6-guide-de-simulation-sous-modelsim)
7. [Conclusion](#7-conclusion)

---

## 1. Introduction

Ce projet consiste à modéliser en VHDL un **processeur RISC 16 bits** à une adresse, puis à le simuler et le valider sous ModelSim. Le processeur implémente un jeu d'instructions réduit (16 instructions), un banc de 64 registres de 16 bits, une unité arithmétique et logique (ALU), et une unité de contrôle basée sur une machine à états finis (FSM) à 5 étapes.

L'objectif est de mettre en application les notions théoriques d'architecture avancée des processeurs, de modélisation VHDL et d'implémentation sur FPGA.

---

## 2. Spécifications du processeur

### 2.1 Registres

Le processeur dispose de **64 registres de 16 bits** (R0 à R63), dont certains ont un rôle spécifique :

| Registre | Numéro | Rôle |
|----------|--------|------|
| **Acc** (Accumulateur) | R0 | Opérande source/destination par défaut |
| **RPC** (Return PC) | R62 | Adresse de retour après un appel de fonction (CAL) |
| **PC** (Program Counter) | R63 | Compteur ordinal (adresse de l'instruction courante) |

### 2.2 Format du mot d'instruction

Le mot d'instruction est codé sur **16 bits** :

```
 15  14  13  12 | 11  10   9   8 |  7  |  6  |  5   4   3   2   1   0
 ─────────────── ──────────────── ───── ───── ─────────────────────────
      cond       |      op       | updt| imm |          val
    (4 bits)     |   (4 bits)    |(1b) |(1b) |       (6 bits)
```

| Champ | Bits | Description |
|-------|------|-------------|
| `cond` | 15-12 | Prédicat conditionnant l'exécution |
| `op` | 11-8 | Opcode de l'instruction |
| `updt` | 7 | Si 1, les drapeaux de statut sont mis à jour |
| `imm` | 6 | Si 0 → `val` = numéro de registre rX ; Si 1 → `val` = valeur immédiate |
| `val` | 5-0 | Numéro de registre ou valeur immédiate (6 bits) |

### 2.3 Jeu d'instructions

Le processeur supporte **16 instructions** :

| Opcode | Mnémonique | Opération | Description |
|--------|------------|-----------|-------------|
| `0000` | **AND** | `Acc = Acc AND operand` | ET logique bit à bit |
| `0001` | **OR** | `Acc = Acc OR operand` | OU logique bit à bit |
| `0010` | **XOR** | `Acc = Acc XOR operand` | OU exclusif bit à bit |
| `0011` | **NOT** | `Acc = NOT Acc` | Complément bit à bit |
| `0100` | **ADD** | `Acc = Acc + operand` | Addition |
| `0101` | **SUB** | `Acc = Acc - operand` | Soustraction |
| `0110` | **LSL** | `Acc = Acc << operand` | Décalage logique à gauche |
| `0111` | **LSR** | `Acc = Acc >> operand` | Décalage logique à droite |
| `1000` | **MTA** | `Acc = operand` | Move To Accumulator |
| `1001` | **MTR** | `rX = operand` | Move To Register |
| `1010` | **MFA** | `rX = Acc` | Move From Accumulator |
| `1011` | **LDR** | `Acc = MEM[operand]` | Load depuis la mémoire |
| `1100` | **STR** | `MEM[operand] = Acc` | Store en mémoire |
| `1101` | **CAL** | `RPC=PC+1; PC=operand` | Appel de sous-programme |
| `1110` | **RET** | `PC = RPC` | Retour de sous-programme |
| `1111` | **STP** | Halt | Arrêt du processeur |

**Syntaxe :** `<mnémonique>{<cond>}{S} operand`

**Exemples :**
- `ANDT r1` → Toujours : Acc = Acc AND r1, sans mise à jour des flags
- `SUBF 0x23` → Jamais exécutée (condition False)
- `MTAP r3` → Si Z=0 et N=0 : Acc = r3
- `MTAN 0xAC` → Si N=1 : Acc = 0x00AC

### 2.4 Drapeaux de statut

Le registre de statut contient **4 drapeaux** (4 bits) :

| Bit | Drapeau | Description |
|-----|---------|-------------|
| 3 | **Z** (Zero) | 1 si le résultat est nul |
| 2 | **N** (Negative) | 1 si le résultat est strictement négatif (bit 15 = 1) |
| 1 | **C** (Carry) | 1 si dépassement de capacité sur 16 bits non signés |
| 0 | **V** (oVerflow) | 1 si dépassement de capacité signé sur 15 bits |

**Règles de mise à jour :**

- **Instructions logiques** (AND, OR, XOR, NOT) : mettent à jour **uniquement Z et N**
- **ADD** : Overflow si deux opérandes de même signe donnent un résultat de signe opposé
- **SUB (A-B)** : Overflow si les opérandes sont de signes opposés et le signe du résultat ≠ signe de A
- **LSL / LSR** : C = OR de tous les bits éjectés ; V = 1 si changement de signe
- Les flags ne sont mis à jour que si le bit `updt` (bit 7) de l'instruction vaut 1

### 2.5 Conditions d'exécution

Chaque instruction est conditionnelle. Le champ `cond` (bits 15-12) détermine si l'instruction s'exécute :

| Code | Mnémonique | Condition | Description |
|------|------------|-----------|-------------|
| `0001` | **T** | Toujours | Exécution inconditionnelle |
| `0010` | **Z** | `Z = 1` | Si résultat nul |
| `0011` | **NZ** | `Z = 0` | Si résultat non nul |
| `0100` | **P** | `Z=0 AND N=0` | Si résultat positif |
| `0101` | **N** | `N = 1` | Si résultat négatif |
| `0110` | **C** | `C = 1` | Si carry |
| `0111` | **NC** | `C = 0` | Si pas de carry |
| `1000` | **V** | `V = 1` | Si overflow |
| `1001` | **NV** | `V = 0` | Si pas d'overflow |
| `0000`, autres | **F** | Jamais | Instruction ignorée |

### 2.6 Cycle d'exécution (FSM)

Toutes les instructions prennent **5 cycles** processeur :

```
 ┌────────┐   ┌────────┐   ┌────────┐   ┌────────┐   ┌────────┐
 │ FETCH1 │──▶│ FETCH2 │──▶│ DECODE │──▶│  EXEC  │──▶│ STORE  │──┐
 └────────┘   └────────┘   └────────┘   └────────┘   └────────┘  │
      ▲                                                           │
      └───────────────────────────────────────────────────────────┘
                         (sauf STP → reste dans STORE)
```

| État | Actions |
|------|---------|
| **FETCH1** | La valeur de PC est mise sur le bus d'adresse vers la mémoire |
| **FETCH2** | Le mot d'instruction lu en mémoire est stocké dans le registre d'instruction |
| **DECODE** | Les valeurs des opérandes sont stockées dans les registres op1 et op2 |
| **EXEC** | L'ALU calcule le résultat ; accès mémoire (LDR/STR) ; PC ← PC+1 ; si CAL : RPC ← PC+1 |
| **STORE** | Le résultat de l'ALU ou de la lecture mémoire est écrit dans le registre cible |

---

## 3. Architecture du processeur

L'architecture globale suit un modèle de datapath classique avec :

```
                    ┌─────────────────────────────────────────────────┐
                    │                UNITÉ DE CONTRÔLE                │
                    │  (FSM: FETCH1→FETCH2→DECODE→EXEC→STORE)        │
                    │                                                 │
                    │  Signaux de commande:                           │
                    │  instr_ce, status_ce, acc_ce, pc_ce,           │
                    │  rpc_ce, rx_ce, ram_we,                        │
                    │  sel_ram_addr, sel_op1, sel_rf_din             │
                    └────────────┬────────────────────────────────────┘
                                 │ signaux de contrôle
                    ┌────────────▼────────────────────────────────────┐
                    │              CHEMIN DE DONNÉES                   │
                    │                                                  │
                    │  ┌──────────┐   ┌────────┐   ┌───────────────┐  │
                    │  │ REGISTRE │   │  BANC   │   │    REGISTRE   │  │
                    │  │ D'INSTR. │   │  DE     │   │   DE STATUT   │  │
                    │  │ (16 bits)│   │ REGISTR.│   │   (4 bits)    │  │
                    │  └──────────┘   │ (64x16) │   └───────────────┘  │
                    │                 └────────┘                       │
                    │       ┌─────────────────────────┐               │
                    │       │         ALU              │               │
                    │       │  (16 opérations)         │               │
                    │       │  op1(Acc) ──┐            │               │
                    │       │  op2(Rx/imm)┘──▶ result  │──▶ flags     │
                    │       └─────────────────────────┘               │
                    │                                                  │
                    │       ┌─────────────────────────┐               │
                    │       │     RAM (256 x 16)      │               │
                    │       │  addr ──▶ dout          │               │
                    │       │  din  ──▶ (we)          │               │
                    │       └─────────────────────────┘               │
                    └──────────────────────────────────────────────────┘
```

**Signaux de contrôle :**

| Signal | Rôle |
|--------|------|
| `instr_ce` | Clock enable du registre d'instruction |
| `status_ce` | Clock enable du registre de statut |
| `acc_ce` | Clock enable de l'accumulateur (R0) |
| `pc_ce` | Clock enable du PC (R63) |
| `rpc_ce` | Clock enable du RPC (R62) |
| `rx_ce` | Clock enable du registre sélectionné par `val` |
| `ram_we` | Write enable de la RAM |
| `sel_ram_addr` | 0 → PC sur bus adresse ; 1 → résultat ALU |
| `sel_op1` | 0 → Acc comme opérande 1 ; 1 → PC |
| `sel_rf_din` | 0 → résultat ALU vers registre ; 1 → donnée RAM |

---

## 4. Description des composants VHDL

### 4.1 Registre d'instruction (`instr_reg`)

**Fichier :** `instr_reg.vhd`

Registre 16 bits avec reset asynchrone et clock enable. Stocke le mot d'instruction lu depuis la RAM durant la phase FETCH2.

```vhdl
entity instr_reg is
    port (
        clk, reset, ce : in  std_logic;
        i              : in  std_logic_vector(15 downto 0);
        o              : out std_logic_vector(15 downto 0)
    );
end instr_reg;
```

**Fonctionnement :**
- `reset = '1'` → sortie remise à zéro
- Front montant de `clk` avec `ce = '1'` → le registre stocke la valeur sur `i`

---

### 4.2 Registre de statut (`status_reg`)

**Fichier :** `status_reg.vhd`

Registre 4 bits stockant les drapeaux Z, N, C, V provenant de l'ALU.

```vhdl
entity status_reg is
    port (
        clk, reset, ce : in  std_logic;
        i              : in  std_logic_vector(3 downto 0);  -- Z, N, C, V
        o              : out std_logic_vector(3 downto 0)
    );
end status_reg;
```

**Fonctionnement :** Identique au registre d'instruction mais sur 4 bits. La mise à jour n'a lieu que si `ce = '1'` (contrôlé par le bit `updt` de l'instruction et la condition).

---

### 4.3 Banc de registres (`register_bank`)

**Fichier :** `register_bank.vhd`

Banc de **64 registres de 16 bits** avec :
- **Lecture asynchrone** : R0 (Acc) et R63 (PC) disponibles en permanence sur `acc_out` et `pc_out` ; tout registre sélectionné par `rx_num` est disponible sur `rx_out`
- **Écriture synchrone** via 4 clock enable indépendants

```vhdl
entity register_bank is
    port (
        clk, reset       : in  std_logic;
        din              : in  std_logic_vector(15 downto 0);
        acc_ce, pc_ce, rpc_ce, rx_ce : in std_logic;
        rx_num           : in  std_logic_vector(5 downto 0);
        rx_out           : out std_logic_vector(15 downto 0);
        acc_out          : out std_logic_vector(15 downto 0);
        pc_out           : out std_logic_vector(15 downto 0)
    );
end register_bank;
```

**Signaux d'écriture :**
- `acc_ce` → écriture dans R0 (accumulateur)
- `pc_ce` → écriture dans R63 (program counter)
- `rpc_ce` → écriture dans R62 (return PC)
- `rx_ce` → écriture dans le registre sélectionné par `rx_num`

**Reset :** Tous les registres sont remis à 0, y compris PC (démarrage à l'adresse 0x0000).

---

### 4.4 Unité Arithmétique et Logique (`alu`)

**Fichier :** `alu.vhd`

L'ALU réalise **16 opérations** sélectionnées par l'opcode :

```vhdl
entity alu is
    port (
        op      : in  std_logic_vector(3 downto 0);
        a       : in  std_logic_vector(15 downto 0);   -- opérande 1 (Acc)
        b       : in  std_logic_vector(15 downto 0);   -- opérande 2 (Rx ou imm)
        result  : out std_logic_vector(15 downto 0);
        flags   : out std_logic_vector(3 downto 0)     -- Z, N, C, V
    );
end alu;
```

**Détail des opérations :**

| Opcode | Opération | Calcul des flags |
|--------|-----------|-----------------|
| `0000` AND | `a AND b` | Z, N uniquement |
| `0001` OR | `a OR b` | Z, N uniquement |
| `0010` XOR | `a XOR b` | Z, N uniquement |
| `0011` NOT | `NOT a` | Z, N uniquement |
| `0100` ADD | `a + b` (17 bits) | Z, N, C (bit 16), V (signé) |
| `0101` SUB | `a - b` (17 bits) | Z, N, C (borrow), V (signé) |
| `0110` LSL | Décalage gauche itératif | Z, N, C (bits éjectés), V (changement signe) |
| `0111` LSR | Décalage droite itératif | Z, N, C (bits éjectés), V (changement signe) |
| `1000`-`1110` | Pass-through (MTA, MTR, MFA, LDR, STR, CAL, RET) | Z, N |
| `1111` STP | Résultat = 0 | — |

**Gestion du carry pour les décalages :** Le carry est calculé par un OR cumulatif de tous les bits éjectés lors du décalage. L'overflow est détecté si le signe du résultat diffère du signe de l'opérande original.

---

### 4.5 Unité de contrôle (`control_unit`)

**Fichier :** `control_unit.vhd`

Machine à états finis (FSM) de type Moore qui génère les signaux de commande en fonction de l'état courant et de l'instruction.

```vhdl
entity control_unit is
    port (
        clk, reset    : in  std_logic;
        instr         : in  std_logic_vector(15 downto 0);
        status        : in  std_logic_vector(3 downto 0);
        instr_ce, status_ce, acc_ce, pc_ce : out std_logic;
        rpc_ce, rx_ce, ram_we              : out std_logic;
        sel_ram_addr, sel_op1, sel_rf_din  : out std_logic;
        state_out     : out std_logic_vector(2 downto 0)
    );
end control_unit;
```

**Table des micro-instructions par état :**

| État | Signaux actifs | Description |
|------|---------------|-------------|
| **FETCH1** | `sel_ram_addr='0'` | PC → bus adresse RAM |
| **FETCH2** | `instr_ce='1'` | RAM → registre d'instruction |
| **DECODE** | (aucun) | Préparation op1, op2 |
| **EXEC** | `pc_ce='1'`, conditionnel: `status_ce`, `rpc_ce`, `ram_we`, `sel_ram_addr` | ALU calcule ; PC+1 ; accès mémoire LDR/STR |
| **STORE** | conditionnel: `acc_ce`, `rx_ce`, `pc_ce`, `sel_rf_din` | Écriture du résultat dans le registre cible |

**Évaluation des conditions :**
```
cond_ok = f(cond_field, status) selon la table des conditions (section 2.5)
```

**Transition STORE → FETCH1** : automatique sauf si `STP` avec condition vraie → reste dans STORE (halt).

---

### 4.6 Mémoire RAM (`ram`)

**Fichier :** `ram.vhd`

Mémoire de **256 mots de 16 bits** avec :
- **Écriture synchrone** (front montant de clk, si `we = '1'`)
- **Lecture asynchrone** (combinatoire)

```vhdl
entity ram is
    generic (ADDR_WIDTH : integer := 16; DATA_WIDTH : integer := 16; DEPTH : integer := 256);
    port (
        clk  : in  std_logic;
        we   : in  std_logic;
        addr : in  std_logic_vector(ADDR_WIDTH-1 downto 0);
        din  : in  std_logic_vector(DATA_WIDTH-1 downto 0);
        dout : out std_logic_vector(DATA_WIDTH-1 downto 0)
    );
end ram;
```

> **Note :** Seuls les 8 bits de poids faible de l'adresse sont utilisés (256 emplacements).

---

### 4.7 Architecture globale (`processeur`)

**Fichier :** `processeur.vhd`

L'architecture globale intègre **tous les composants** dans un seul fichier avec une description comportementale RTL. Les composants sont fusionnés en un processus séquentiel unique pour simplifier les interconnexions.

```vhdl
entity processeur is
    port (
        clk       : in  std_logic;
        reset     : in  std_logic;
        state_out : out std_logic_vector(2 downto 0);
        acc_dbg   : out std_logic_vector(15 downto 0);
        pc_dbg    : out std_logic_vector(15 downto 0)
    );
end processeur;
```

**Interconnexions principales :**

```
  RAM ──(dout)──▶ instr_word (FETCH2)
                 ──▶ op1_reg / op2_reg (DECODE)
                       │
                       ▼
                     ALU ──▶ alu_res_reg (EXEC)
                              │
                       ┌──────┴──────┐
                       ▼             ▼
                   regs(0)      regs(Rx)     (STORE)
                    (Acc)      ou regs(63)
                                  (PC)
```

**Programme de test pré-chargé en RAM :**

| Adresse | Code | Instruction | Effet |
|---------|------|-------------|-------|
| 0x00 | `0x1845` | `MTAT 5` | Acc = 5 |
| 0x01 | `0x14C3` | `ADDTS 3` | Acc = 5 + 3 = 8 |
| 0x02 | `0x15C2` | `SUBTS 2` | Acc = 8 - 2 = 6 |
| 0x03 | `0x1F00` | `STPT` | Arrêt du processeur |

**Encodage détaillé de `MTAT 5` (0x1845) :**
```
cond=0001 | op=1000 | updt=0 | imm=1 | val=000101
  T(true)    MTA      non       imm      5
= 0001_1000_0100_0101 = 0x1845
```

---

## 5. Testbenches et validation

### 5.1 Testbench ALU

**Fichier :** `tb_alu.vhd`

Teste les opérations principales de l'ALU de manière combinatoire :

| Test | Opération | Entrées | Résultat attendu |
|------|-----------|---------|------------------|
| 1 | AND | `0xFF0F AND 0x0FF0` | `0x0F00` |
| 2 | OR | `0xFF00 OR 0x00FF` | `0xFFFF` |
| 3 | ADD | `0x0005 + 0x0003` | `0x0008` |
| 4 | SUB | `0x000A - 0x0003` | `0x0007` |
| 5 | ADD overflow | `0x7FFF + 0x0001` | `0x8000`, V=1 |
| 6 | NOT | `NOT 0x00FF` | `0xFF00` |
| 7 | LSL | `0x0001 << 1` | `0x0002` |
| 8 | MTA | `b=0x1234` | `0x1234` |

### 5.2 Testbench Banc de registres

**Fichier :** `tb_register_bank.vhd`

Vérifie les opérations d'écriture/lecture :

| Test | Action | Vérification |
|------|--------|-------------|
| 1 | Écriture `0xABCD` dans Acc (R0) via `acc_ce` | `acc_out = 0xABCD` |
| 2 | Écriture `0x1234` dans R5 via `rx_ce` | `rx_out = 0x1234` (avec `rx_num=5`) |
| 3 | Écriture `0x0010` dans PC (R63) via `pc_ce` | `pc_out = 0x0010` |

### 5.3 Testbench Processeur complet

**Fichier :** `tb_processeur.vhd`

Exécute le programme de test pré-chargé et vérifie le résultat final :

**Programme exécuté :**
1. `MTAT 5` → Acc = 5
2. `ADDTS 3` → Acc = 8 (avec mise à jour flags)
3. `SUBTS 2` → Acc = 6 (avec mise à jour flags)
4. `STPT` → Halt

**Résultats attendus après 30 cycles :**
- `Acc = 0x0006` (valeur 6)
- `PC = 0x0003` (arrêté à l'adresse 3)

**Chronogramme attendu :**
```
Cycle :  1    2    3    4    5    6    7    8    ...  20
State : F1   F2   DEC  EXE  STO  F1   F2   DEC  ...  STO(halt)
  PC  :  0    0    0    0    1    1    1    1    ...   3
  Acc :  0    0    0    0    0    5    5    5    ...   6
```

---

## 6. Guide de simulation sous ModelSim

### Compilation

```tcl
# Créer la bibliothèque de travail
vlib work

# Compiler les composants individuels
vcom -93 status_reg.vhd
vcom -93 instr_reg.vhd
vcom -93 register_bank.vhd
vcom -93 alu.vhd
vcom -93 control_unit.vhd
vcom -93 ram.vhd

# Compiler l'architecture globale
vcom -93 processeur.vhd

# Compiler les testbenches
vcom -93 tb_alu.vhd
vcom -93 tb_register_bank.vhd
vcom -93 tb_processeur.vhd
```

### Simulation

```tcl
# Simuler le testbench ALU
vsim work.tb_alu
run -all

# Simuler le testbench banc de registres
vsim work.tb_register_bank
run -all

# Simuler le processeur complet
vsim work.tb_processeur
add wave -r /*
run 500 ns
```

### Signaux à observer

Pour le processeur complet, ajouter les signaux suivants dans la fenêtre Wave :

```tcl
add wave /tb_processeur/uut/clk
add wave /tb_processeur/uut/reset
add wave /tb_processeur/uut/state_r
add wave /tb_processeur/uut/instr_word
add wave -radix hex /tb_processeur/uut/regs(0)
add wave -radix hex /tb_processeur/uut/regs(63)
add wave -radix hex /tb_processeur/uut/alu_result
add wave /tb_processeur/uut/status
add wave /tb_processeur/uut/cond_ok
```

---

## 7. Conclusion

Ce projet implémente un **processeur RISC 16 bits complet** en VHDL comprenant :

- **64 registres** de 16 bits avec accès asynchrone en lecture
- **16 instructions** couvrant les opérations arithmétiques, logiques, de transfert, d'accès mémoire et de contrôle de flux
- **Exécution conditionnelle** basée sur 10 prédicats évalués sur 4 drapeaux de statut
- **Pipeline à 5 étapes** : FETCH1 → FETCH2 → DECODE → EXEC → STORE
- **Mémoire RAM** de 256 mots de 16 bits

Les fichiers VHDL fournis sont :

| Fichier | Description | Lignes |
|---------|-------------|--------|
| `instr_reg.vhd` | Registre d'instruction 16 bits | 27 |
| `status_reg.vhd` | Registre de statut 4 bits | 26 |
| `register_bank.vhd` | Banc de 64 registres 16 bits | 57 |
| `alu.vhd` | Unité arithmétique et logique | 116 |
| `control_unit.vhd` | Unité de contrôle (FSM) | 170 |
| `ram.vhd` | Mémoire RAM 256x16 | 38 |
| `processeur.vhd` | Architecture globale intégrée | ~265 |
| `tb_alu.vhd` | Testbench ALU | ~60 |
| `tb_register_bank.vhd` | Testbench banc de registres | ~55 |
| `tb_processeur.vhd` | Testbench processeur complet | ~60 |

La validation par simulation sous ModelSim confirme le bon fonctionnement de chaque composant individuellement ainsi que du processeur dans son ensemble.
