.include "M328PDEF.inc"

.cseg
.org 0x0000
    RJMP INICIO

;--- Interrupción on-change en PORTC (PCINT[14:8]) ---
.org PCI1addr
    RJMP ISR_BOTONES

;--- Interrupción Timer0 Compare Match A (CTC) ---
.org OC0Aaddr
    RJMP ISR_TMR0


; TABLA 7 SEGMENTOS (ANODO COMUN) 0..F
; bits PD6..PD0 = a b c d e f g   (0 enciende)

tabla7seg:
.DB 0x81,0xCF,0x92,0x86,0xCC,0xA4,0xA0,0x8F,0x80,0x84,0x88,0xE0,0xB1,0xC2,0xB0,0xB8


; INICIO

INICIO:
    ; Stack
    LDI R16, LOW(RAMEND)
    OUT SPL, R16
    LDI R16, HIGH(RAMEND)
    OUT SPH, R16

    ;  LEDs PB0..PB3 salida 
    LDI R16, 0b00001111
    OUT DDRB, R16

    ;  Display en PORTD salida 
    LDI R16, 0xFF
    OUT DDRD, R16
    LDI R16, 0xFF
    OUT PORTD, R16

    ; UART off (para usar PD0/PD1 sin lío)
    LDI R16, 0x00
    STS UCSR0B, R16

    ;  Botones en PC0/PC1 entrada + pull-up 
    IN   R16, DDRC
    ANDI R16, 0b11111100
    OUT  DDRC, R16

    IN   R16, PORTC
    ORI  R16, 0b00000011
    OUT  PORTC, R16

    ;  Inicializaciones 
    CLR R21        ; contador botones (0..15)
    CLR R22        ; banderas eventos (bit0 subir, bit1 bajar)
    IN  R23, PINC  ; estado previo PINC para detectar cambios

    CLR R24        ; ticks de timer (0..99)
    CLR R25        ; contador “segundos” (0..15) mostrado en 7seg

    RCALL MOSTRAR_LEDS
    RCALL MOSTRAR_7SEG

    
    ; Configurar PCINT para PC0 (PCINT8) y PC1 (PCINT9)
    
    LDI R16, (1<<PCINT8) | (1<<PCINT9)
    STS PCMSK1, R16

    LDI R16, (1<<PCIE1)
    STS PCICR, R16

    ; Configurar Timer0 en CTC para ~10ms por ISR

    ; Fcpu=16MHz, prescaler=1024 =  tick=64us

    ; 10ms / 64us ? 156.25  => OCR0A=155 (~9.984ms)

    LDI R16, (1<<WGM01)
    OUT TCCR0A, R16

    LDI R16, (1<<CS02) | (1<<CS00)   ; prescaler 1024
    OUT TCCR0B, R16

    LDI R16, 155
    OUT OCR0A, R16

    ; habilitar interrupción Compare Match A Timer0
    LDI R16, (1<<OCIE0A)
    STS TIMSK0, R16

    SEI
	

; LOOP PRINCIPAL (solo atiende flags de botones)

PRINCIPAL:
    ; ¿evento subir?
    SBRS R22, 0
    RJMP REVISAR_BAJAR
    CBR  R22, (1<<0) ; Mi configuracion de flag 

    INC  R21 
    
    RCALL MOSTRAR_LEDS

REVISAR_BAJAR:
    ; ¿evento bajar?
    SBRS R22, 1
    RJMP PRINCIPAL
    CBR  R22, (1<<1)

    DEC  R21
    ANDI R21, 0x0F
    RCALL MOSTRAR_LEDS
    RJMP PRINCIPAL


; ISR BOTONES (PCINT1) - CORTA
; Detecta qué cambió y si quedó en 0  ? “presionado”

ISR_BOTONES:
    ; guardar contexto mínimo
    IN   R0, SREG
    PUSH R0
    PUSH R16
    PUSH R17

    IN   R16, PINC
    MOV  R17, R16
    EOR  R17, R23        ; bits que cambiaron
    MOV  R23, R16        ; actualizar estado previo

    ; PC0 cambió y quedó en 0 ? subir
    SBRS R17, 0
    RJMP ISR_REV_PC1 
    SBRC R16, 0
    RJMP ISR_REV_PC1
    SBR  R22, (1<<0)

ISR_REV_PC1:
    ; PC1 cambió y quedó en 0 ? bajar
    SBRS R17, 1
    RJMP ISR_FIN_BOT
    SBRC R16, 1
    RJMP ISR_FIN_BOT
    SBR  R22, (1<<1)

ISR_FIN_BOT:
    POP  R17
    POP  R16
    POP  R0
    OUT  SREG, R0
    RETI


; ISR TIMER0 COMPA (~10ms)
; Junta 100 ticks ? 1000ms ? incrementa R25 (0..F) y actualiza 7seg

ISR_TMR0:
    IN   R0, SREG
    PUSH R0
    PUSH R16
    PUSH R17
    PUSH ZL
    PUSH ZH

    INC  R24
    CPI  R24, 100
    BRLO TMR_SALIR

    CLR  R24

    INC  R25
    ANDI R25, 0x0F
    RCALL MOSTRAR_7SEG

TMR_SALIR:
    POP  ZH
    POP  ZL
    POP  R17
    POP  R16
    POP  R0
    OUT  SREG, R0
    RETI

; Mostrar R21 en PB0..PB3

MOSTRAR_LEDS:
    IN   R16, PORTB
    ANDI R16, 0b11110000
    OR   R16, R21
    OUT  PORTB, R16
    RET


; Mostrar R25 en 7-seg (PORTD)

MOSTRAR_7SEG:
    LDI ZH, HIGH(tabla7seg<<1)
    LDI ZL, LOW(tabla7seg<<1)

    MOV R16, R25
    ANDI R16, 0x0F

    ADD ZL, R16
    CLR R17
    ADC ZH, R17

    LPM R16, Z
    OUT PORTD, R16
    RET
