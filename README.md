# Processeur RISC 16 bits — VHDL

Modélisation et implémentation en VHDL d'un processeur RISC 16 bits à accumulateur.

## Architecture

```
tutoRisc/
├── A_regs/        Registres (instruction, statut, banc de registres)
├── B_alu/         Unité arithmétique et logique
├── C_control/     Unité de contrôle (FSM)
└── D_proc/        Architecture globale du processeur
```

## Description du processeur

- **16 bits**, architecture à **accumulateur**
- **64 registres** de 16 bits :
  - R0  : accumulateur (Acc)
  - R62 : compteur ordinal de retour (RPC)
  - R63 : compteur ordinal (PC), reset à `0xA000`
- **5 cycles** par instruction : `fetch1 → fetch2 → decode → exec → store`

### Format du mot d'instruction

| Bits  | Champ  | Description                                      |
|-------|--------|--------------------------------------------------|
| 15–12 | `cond` | Condition d'exécution                            |
| 11–8  | `op`   | Opcode (16 instructions)                         |
| 7     | `updt` | Mise à jour des drapeaux de statut               |
| 6     | `imm`  | 0 = numéro de registre rX, 1 = valeur immédiate  |
| 5–0   | `val`  | Numéro de registre ou valeur immédiate           |

### Jeu d'instructions

| Opcode | Code | Action                       |
|--------|------|------------------------------|
| AND    | 0000 | Acc ← Acc AND rX/X           |
| OR     | 0001 | Acc ← Acc OR rX/X            |
| XOR    | 0010 | Acc ← Acc XOR rX/X           |
| NOT    | 0011 | Acc ← NOT rX/X               |
| ADD    | 0100 | Acc ← Acc + rX/X             |
| SUB    | 0101 | Acc ← Acc − rX/X             |
| LSL    | 0110 | Acc ← Acc << rX/X            |
| LSR    | 0111 | Acc ← Acc >> rX/X            |
| LDA    | 1000 | Acc ← mem[rX/X]              |
| STA    | 1001 | mem[rX/X] ← Acc              |
| MTA    | 1010 | Acc ← rX/X                   |
| MTR    | 1011 | rX ← Acc                     |
| JRP    | 1100 | PC ← PC + rX/X               |
| JRN    | 1101 | PC ← PC − rX/X               |
| JPR    | 1110 | PC ← rX/X                    |
| CAL    | 1111 | RPC ← PC+1 ; PC ← rX/X      |

### Drapeaux de statut (ZNCV)

| Bit | Flag | Signification                             |
|-----|------|-------------------------------------------|
| 3   | Z    | Résultat nul                              |
| 2   | N    | Résultat strictement négatif              |
| 1   | C    | Dépassement non signé / bit(s) éjecté(s)  |
| 0   | V    | Dépassement signé (overflow)              |

Les instructions logiques (AND, OR, XOR, NOT) mettent à jour Z et N uniquement.

### Conditions d'exécution

| Code | Condition | Expression            |
|------|-----------|-----------------------|
| 0000 | F         | Jamais (0)            |
| 0001 | T         | Toujours (1)          |
| 0010 | Z         | Z = 1                 |
| 0011 | NZ        | Z = 0                 |
| 0100 | P         | Z=0 et N=0            |
| 0101 | NP        | Z=1 ou N=1            |
| 0110 | N         | N = 1                 |
| 0111 | NN        | N = 0                 |
| 1000 | C         | C = 1                 |
| 1001 | NC        | C = 0                 |
| 1010 | V         | V = 1                 |
| 1011 | NV        | V = 0                 |

## Composants VHDL

### `A_regs/regs.vhd`

Trois entités dans un même fichier :

- **`instr_reg`** — Registre d'instruction 16 bits, synchrone avec reset asynchrone et clock enable. Décode les 5 champs du mot d'instruction.
- **`status_reg`** — Registre de statut 4 bits (ZNCV), synchrone avec reset asynchrone et clock enable.
- **`reg_file`** — Banc de 64 registres 16 bits. Lectures asynchrones de Acc, PC et rX. Écritures synchrones pilotées par `acc_ce`, `pc_ce`, `rpc_ce` ou `rx_ce`.

### `B_alu/alu.vhd`

- **`alu`** — Calcule le résultat et les 4 drapeaux de statut pour les 16 instructions. Les décalages LSL/LSR utilisent le signe de l'opérande i2 pour déterminer la direction.

### `C_control/control.vhd`

- **`control`** — FSM 5 états générant tous les signaux de contrôle : enables de registres (`*_ce`), `ram_we`, et sélecteurs de multiplexeurs (`sel_ram_addr`, `sel_op1`, `sel_rf_din`). Évalue la condition de l'instruction avant d'activer les écritures.

### `D_proc/proc.vhd`

- **`proc`** — Architecture structurelle assemblant les 5 composants ci-dessus, plus :
  - Registres pipeline `op1_r`, `op2_r`, `res_r`
  - Multiplexeur op1 : Acc ou PC (pour JRP/JRN)
  - Multiplexeur op2 : rX ou valeur immédiate étendue
  - Multiplexeur `rf_din` : résultat ALU, lecture mémoire ou PC+1
  - Multiplexeur adresse RAM : PC (fetch) ou op2 (accès données)

## Simulation

Chaque dossier contient un fichier `*_test.vhd` servant de banc de test :

```
A_regs/regs_test.vhd    → instr_reg_test, status_reg_test, reg_file_test
B_alu/alu_test.vhd      → alu_test
C_control/control_test.vhd → control_test
D_proc/proc_test.vhd    → proc_test (composants dummy)
```

Ordre de compilation recommandé sous ModelSim :

```tcl
vcom A_regs/regs.vhd
vcom B_alu/alu.vhd
vcom C_control/control.vhd
vcom D_proc/proc.vhd
```
