; ============================================================
; Projet Architecture des ordinateurs V2
; Système d'enregistrement du personnel - x86 32-bit Linux
; ============================================================

section .data

    ; --- Messages du menu ---
    msg_menu        db  10, "$gewu: Choisissez une operation:", 10
                    db  "$gewu: 1 Enregistrer du personnel", 10
                    db  "$gewu: 2 Lister des personnes enregistrees", 10
                    db  "$gewu: 3 Supprimer une personne specifique", 10
                    db  "$gewu: 4 Afficher la plus agee et la plus jeune", 10
                    db  "$gewu: 5 Afficher l'age moyen", 10
                    db  "$gewu: 6 Quitter le programme", 10
                    db  "$gewu: > ", 0
    len_menu        equ $ - msg_menu

    msg_enreg       db  10, "$gewu: Enregistrement des personnes:", 10, "$gewu: ", 0
    len_enreg       equ $ - msg_enreg

    msg_liste       db  10, "$gewu: Liste des personnes:", 10, 0
    len_liste       equ $ - msg_liste

    msg_suppr       db  10, "$gewu: Suppression la personne:", 10, "$gewu: ", 0
    len_suppr       equ $ - msg_suppr

    msg_agee        db  10, "$gewu: Plus agee et plus jeune:", 10, 0
    len_agee        equ $ - msg_agee

    msg_moyen       db  10, "$gewu: Age en moyenne:", 10, "$gewu: ", 0
    len_moyen       equ $ - msg_moyen

    msg_confirm     db  "$gewu: Personne ", 0
    len_confirm     equ $ - msg_confirm

    msg_suppok      db  " a ete supprimee !", 10, 0
    len_suppok      equ $ - msg_suppok

    msg_nexiste     db  "$gewu: Cette personne n'existe pas !", 10, 0
    len_nexiste     equ $ - msg_nexiste

    msg_vide        db  "$gewu: Aucune personne enregistree !", 10, 0
    len_vide        equ $ - msg_vide

    msg_prefix      db  "$gewu: ", 0
    len_prefix      equ $ - msg_prefix

    msg_space       db  " ", 0
    msg_newline     db  10, 0
    msg_open_par    db  "(", 0
    msg_close_par   db  ")", 10, 0

    ; --- Stockage des données ---
    ; Chaque personne : 32 octets nom + 4 octets âge = 36 octets
    ; Max 100 personnes
    MAX_PERSONS     equ 100
    NAME_SIZE       equ 32
    ENTRY_SIZE      equ 36             ; NAME_SIZE + 4 (age)

    persons         times (MAX_PERSONS * ENTRY_SIZE) db 0   ; tableau de personnes
    nb_persons      dd  0              ; nombre de personnes enregistrées

    ; buffers temporaires
    input_buf       times 64 db 0      ; buffer de saisie générale
    num_buf         times 12 db 0      ; buffer pour conversion entier->chaîne

section .text
    global _start

; ============================================================
; POINT D'ENTRÉE
; ============================================================
_start:
.loop_menu:
    ; Afficher le menu
    mov     eax, 4                     ; syscall write
    mov     ebx, 1                     ; stdout
    mov     ecx, msg_menu              ; message menu
    mov     edx, len_menu              ; longueur
    int     0x80                       ; appel système

    ; Lire le choix utilisateur
    mov     eax, 3                     ; syscall read
    mov     ebx, 0                     ; stdin
    mov     ecx, input_buf             ; buffer
    mov     edx, 4                     ; max 4 octets
    int     0x80

    ; Récupérer le premier caractère saisi
    movzx   eax, byte [input_buf]      ; charger le caractère
    cmp     eax, '1'                   ; comparer avec '1'
    je      .do_enreg                  ; si '1', enregistrer
    cmp     eax, '2'                   ; comparer avec '2'
    je      .do_liste                  ; si '2', lister
    cmp     eax, '3'                   ; comparer avec '3'
    je      .do_suppr                  ; si '3', supprimer
    cmp     eax, '4'                   ; comparer avec '4'
    je      .do_agee                   ; si '4', age extremes
    cmp     eax, '5'                   ; comparer avec '5'
    je      .do_moyen                  ; si '5', age moyen
    cmp     eax, '6'                   ; comparer avec '6'
    je      .do_quit                   ; si '6', quitter
    jmp     .loop_menu                 ; sinon, reboucler

.do_enreg:
    call    enregistrer                ; appel fonction enregistrement
    jmp     .loop_menu                 ; retour au menu

.do_liste:
    call    lister                     ; appel fonction liste
    jmp     .loop_menu

.do_suppr:
    call    supprimer                  ; appel fonction suppression
    jmp     .loop_menu

.do_agee:
    call    age_extremes               ; appel fonction ages extrêmes
    jmp     .loop_menu

.do_moyen:
    call    age_moyen                  ; appel fonction age moyen
    jmp     .loop_menu

.do_quit:
    mov     eax, 1                     ; syscall exit
    mov     ebx, 0                     ; code retour 0
    int     0x80                       ; quitter le programme

; ============================================================
; FONCTION: enregistrer
; Lit "Nom Age" depuis stdin et stocke dans persons[]
; ============================================================
enregistrer:
    push    ebx                        ; sauvegarder registres
    push    ecx
    push    edx
    push    esi
    push    edi

    ; Afficher prompt
    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_enreg
    mov     edx, len_enreg
    int     0x80

    ; Lire la ligne "Nom Age"
    mov     eax, 3                     ; syscall read
    mov     ebx, 0                     ; stdin
    mov     ecx, input_buf             ; buffer
    mov     edx, 63                    ; max 63 octets
    int     0x80
    ; eax = nombre d'octets lus

    ; Trouver la place pour cette personne
    mov     esi, [nb_persons]          ; nombre actuel de personnes
    cmp     esi, MAX_PERSONS           ; vérifier si tableau plein
    jge     .enreg_done                ; si plein, ne pas enregistrer

    ; Calculer l'adresse de la nouvelle entrée : persons + esi * ENTRY_SIZE
    mov     eax, esi                   ; index
    mov     ecx, ENTRY_SIZE            ; taille d'une entrée
    imul    eax, ecx                   ; offset = index * ENTRY_SIZE
    add     eax, persons               ; adresse de l'entrée
    mov     edi, eax                   ; edi pointe sur le nom

    ; Copier le nom depuis input_buf jusqu'à espace ou fin
    mov     esi, input_buf             ; source: input_buf
    mov     ecx, 0                     ; compteur d'octets du nom

.copy_name:
    movzx   eax, byte [esi + ecx]      ; charger octet
    cmp     eax, ' '                   ; espace ?
    je      .name_done                 ; fin du nom
    cmp     eax, 9                     ; tabulation ?
    je      .name_done
    cmp     eax, 10                    ; newline ?
    je      .name_done
    cmp     eax, 0                     ; fin de chaîne ?
    je      .name_done
    cmp     ecx, NAME_SIZE - 1         ; limite de nom
    jge     .name_done
    mov     [edi + ecx], al            ; stocker l'octet dans le nom
    inc     ecx                        ; incrémenter compteur
    jmp     .copy_name                 ; continuer

.name_done:
    mov     byte [edi + ecx], 0        ; terminer le nom par 0

    ; Avancer esi pour pointer sur le nombre (sauter les séparateurs)
    add     esi, ecx                   ; esi pointe sur le séparateur

.skip_sep:
    movzx   eax, byte [esi]            ; charger octet
    cmp     eax, ' '                   ; espace ?
    je      .skip_next
    cmp     eax, 9                     ; tabulation ?
    je      .skip_next
    jmp     .parse_age                 ; sinon: début du nombre
.skip_next:
    inc     esi                        ; avancer
    jmp     .skip_sep

.parse_age:
    ; Convertir la chaîne en entier (age)
    mov     eax, 0                     ; accumulateur = 0
.parse_digit:
    movzx   ecx, byte [esi]            ; charger octet
    cmp     ecx, '0'                   ; comparer avec '0'
    jl      .age_done                  ; si < '0': fin
    cmp     ecx, '9'                   ; comparer avec '9'
    jg      .age_done                  ; si > '9': fin
    sub     ecx, '0'                   ; convertir en valeur numérique
    imul    eax, eax, 10               ; eax = eax * 10
    add     eax, ecx                   ; eax += chiffre
    inc     esi                        ; avancer dans le buffer
    jmp     .parse_digit

.age_done:
    ; Calculer l'adresse du champ âge: edi + NAME_SIZE
    mov     [edi + NAME_SIZE], eax     ; stocker l'âge

    ; Incrémenter le compteur de personnes
    inc     dword [nb_persons]

.enreg_done:
    pop     edi                        ; restaurer registres
    pop     esi
    pop     edx
    pop     ecx
    pop     ebx
    ret

; ============================================================
; FONCTION: lister
; Affiche toutes les personnes enregistrées
; ============================================================
lister:
    push    eax
    push    ebx
    push    ecx
    push    edx
    push    esi
    push    edi

    ; Afficher en-tête
    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_liste
    mov     edx, len_liste
    int     0x80

    mov     esi, [nb_persons]          ; nombre de personnes
    cmp     esi, 0                     ; aucune personne ?
    je      .liste_vide                ; si vide, message vide

    mov     edi, 0                     ; index de boucle (0-based)

.liste_loop:
    cmp     edi, esi                   ; atteint la fin ?
    jge     .liste_done

    ; Afficher "$gewu: "
    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_prefix
    mov     edx, len_prefix
    int     0x80

    ; Afficher le numéro (edi + 1)
    mov     eax, edi
    inc     eax                        ; numéro 1-based
    call    print_int                  ; afficher entier

    ; Afficher espace
    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_space
    mov     edx, 1
    int     0x80

    ; Calculer adresse de la personne
    mov     eax, edi
    mov     ecx, ENTRY_SIZE
    imul    eax, ecx
    add     eax, persons               ; eax = adresse de l'entrée

    ; Afficher le nom
    push    eax                        ; sauver l'adresse
    call    print_str                  ; afficher la chaîne à [eax]
    pop     eax                        ; restaurer

    ; Afficher espace
    push    eax
    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_space
    mov     edx, 1
    int     0x80
    pop     eax

    ; Afficher l'âge
    mov     eax, [eax + NAME_SIZE]     ; charger l'âge
    call    print_int

    ; Afficher newline
    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_newline
    mov     edx, 1
    int     0x80

    inc     edi                        ; passer à la personne suivante
    jmp     .liste_loop

.liste_vide:
    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_vide
    mov     edx, len_vide
    int     0x80

.liste_done:
    pop     edi
    pop     esi
    pop     edx
    pop     ecx
    pop     ebx
    pop     eax
    ret

; ============================================================
; FONCTION: supprimer
; Supprime la personne dont le numéro est saisi
; ============================================================
supprimer:
    push    eax
    push    ebx
    push    ecx
    push    edx
    push    esi
    push    edi

    ; Afficher prompt suppression
    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_suppr
    mov     edx, len_suppr
    int     0x80

    ; Lire le numéro
    mov     eax, 3
    mov     ebx, 0
    mov     ecx, input_buf
    mov     edx, 8
    int     0x80

    ; Parser le numéro saisi
    mov     esi, input_buf
    mov     eax, 0
.parse_num:
    movzx   ecx, byte [esi]
    cmp     ecx, '0'
    jl      .num_done
    cmp     ecx, '9'
    jg      .num_done
    sub     ecx, '0'
    imul    eax, eax, 10
    add     eax, ecx
    inc     esi
    jmp     .parse_num
.num_done:
    ; eax = numéro saisi (1-based)

    ; Vérifier validité: 1 <= eax <= nb_persons
    cmp     eax, 1                     ; trop petit ?
    jl      .suppr_invalid
    cmp     eax, [nb_persons]          ; trop grand ?
    jg      .suppr_invalid

    ; Convertir en index 0-based
    dec     eax                        ; index = numero - 1
    mov     edi, eax                   ; edi = index à supprimer

    ; Afficher confirmation avant suppression
    ; "$gewu: Personne N Nom a ete supprimee !"
    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_confirm
    mov     edx, len_confirm
    int     0x80

    ; Afficher le numéro (edi + 1)
    mov     eax, edi
    inc     eax
    call    print_int

    ; Afficher espace
    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_space
    mov     edx, 1
    int     0x80

    ; Afficher le nom de la personne supprimée
    mov     eax, edi
    mov     ecx, ENTRY_SIZE
    imul    eax, ecx
    add     eax, persons
    call    print_str

    ; Afficher " a ete supprimee !"
    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_suppok
    mov     edx, len_suppok
    int     0x80

    ; Décaler toutes les entrées suivantes d'une position vers le haut
    mov     esi, edi                   ; esi = index courant
    mov     ecx, [nb_persons]          ; nombre total
    dec     ecx                        ; dernière entrée valide

.shift_loop:
    cmp     esi, ecx                   ; atteint la fin ?
    jge     .shift_done

    ; Copier entrée [esi+1] vers entrée [esi]
    push    ecx
    push    esi

    ; source: persons + (esi+1) * ENTRY_SIZE
    mov     eax, esi
    inc     eax
    mov     ecx, ENTRY_SIZE
    imul    eax, ecx
    add     eax, persons
    mov     edx, eax                   ; edx = source

    ; dest: persons + esi * ENTRY_SIZE
    mov     eax, esi
    mov     ecx, ENTRY_SIZE
    imul    eax, ecx
    add     eax, persons
    mov     edi, eax                   ; edi = dest

    ; Copier ENTRY_SIZE octets
    mov     ecx, ENTRY_SIZE
.copy_entry:
    mov     al, [edx]                  ; lire octet source
    mov     [edi], al                  ; écrire octet dest
    inc     edx                        ; avancer source
    inc     edi                        ; avancer dest
    dec     ecx                        ; décrémenter compteur
    cmp     ecx, 0
    jne     .copy_entry

    pop     esi
    pop     ecx
    inc     esi                        ; passer à l'entrée suivante
    jmp     .shift_loop

.shift_done:
    ; Effacer la dernière entrée (maintenant en double)
    mov     eax, [nb_persons]
    dec     eax                        ; index de la dernière (0-based)
    mov     ecx, ENTRY_SIZE
    imul    eax, ecx
    add     eax, persons               ; adresse
    mov     ecx, ENTRY_SIZE
.clear_last:
    mov     byte [eax], 0              ; mettre à zéro
    inc     eax
    dec     ecx
    cmp     ecx, 0
    jne     .clear_last

    ; Décrémenter le compteur
    dec     dword [nb_persons]

    ; Réafficher la liste
    call    lister
    jmp     .suppr_done

.suppr_invalid:
    ; Afficher message erreur
    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_nexiste
    mov     edx, len_nexiste
    int     0x80

.suppr_done:
    pop     edi
    pop     esi
    pop     edx
    pop     ecx
    pop     ebx
    pop     eax
    ret

; ============================================================
; FONCTION: age_extremes
; Affiche la personne la plus âgée et la plus jeune
; ============================================================
age_extremes:
    push    eax
    push    ebx
    push    ecx
    push    edx
    push    esi
    push    edi

    ; Afficher en-tête
    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_agee
    mov     edx, len_agee
    int     0x80

    mov     esi, [nb_persons]          ; nombre de personnes
    cmp     esi, 0
    je      .extremes_vide

    ; Trouver index de la plus âgée et de la plus jeune
    ; Initialiser avec la première personne
    mov     eax, [persons + NAME_SIZE] ; âge de la personne 0
    mov     ecx, eax                   ; max_age = age[0]
    mov     edx, eax                   ; min_age = age[0]
    mov     ebx, 0                     ; idx_max = 0
    mov     edi, 0                     ; idx_min = 0

    push    esi                        ; sauver nb_persons
    mov     esi, 1                     ; commencer à l'index 1

.extremes_loop:
    mov     ecx, [nb_persons]          ; recharger nb
    cmp     esi, ecx
    jge     .extremes_found

    ; charger age de persons[esi]
    mov     eax, esi
    mov     ecx, ENTRY_SIZE
    imul    eax, ecx
    add     eax, persons
    mov     eax, [eax + NAME_SIZE]     ; age courant

    ; comparer avec max
    mov     ecx, ebx                   ; idx_max dans ecx temporaire
    push    ecx
    mov     ecx, esi
    ; recharger max_age
    push    eax
    mov     eax, ecx                   ; idx_max
    pop     eax
    ; Utilisons la pile pour stocker max_age et min_age
    ; On va simplifier: utiliser des variables locales sur la pile
    pop     ecx
    inc     esi
    jmp     .extremes_loop

.extremes_found:
    pop     esi

    ; --- Approche simplifiée: deux passes ---
    ; Passe 1: trouver la plus âgée
    mov     eax, 0                     ; idx_max = 0
    mov     ecx, [persons + NAME_SIZE] ; max_age = age[0]
    mov     esi, 1
.find_max:
    cmp     esi, [nb_persons]
    jge     .max_found
    push    eax
    push    ecx
    mov     eax, esi
    mov     ecx, ENTRY_SIZE
    imul    eax, ecx
    add     eax, persons
    mov     edx, [eax + NAME_SIZE]     ; age courant
    pop     ecx
    pop     eax
    cmp     edx, ecx                   ; age > max_age ?
    jle     .not_max
    mov     ecx, edx                   ; nouveau max
    mov     eax, esi                   ; nouvel index max
.not_max:
    inc     esi
    jmp     .find_max
.max_found:
    ; eax = idx_max, ecx = max_age
    push    eax                        ; sauver idx_max

    ; Passe 2: trouver la plus jeune
    mov     eax, 0                     ; idx_min = 0
    mov     ecx, [persons + NAME_SIZE] ; min_age = age[0]
    mov     esi, 1
.find_min:
    cmp     esi, [nb_persons]
    jge     .min_found
    push    eax
    push    ecx
    mov     eax, esi
    mov     ecx, ENTRY_SIZE
    imul    eax, ecx
    add     eax, persons
    mov     edx, [eax + NAME_SIZE]
    pop     ecx
    pop     eax
    cmp     edx, ecx
    jge     .not_min
    mov     ecx, edx
    mov     eax, esi
.not_min:
    inc     esi
    jmp     .find_min
.min_found:
    ; eax = idx_min
    mov     edi, eax                   ; sauver idx_min
    pop     esi                        ; restaurer idx_max dans esi

    ; Afficher la plus âgée (idx = esi)
    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_prefix
    mov     edx, len_prefix
    int     0x80

    mov     eax, esi
    inc     eax
    call    print_int

    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_space
    mov     edx, 1
    int     0x80

    mov     eax, esi
    mov     ecx, ENTRY_SIZE
    imul    eax, ecx
    add     eax, persons
    push    eax
    call    print_str
    pop     eax

    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_space
    mov     edx, 1
    int     0x80

    mov     eax, esi
    mov     ecx, ENTRY_SIZE
    imul    eax, ecx
    add     eax, persons
    mov     eax, [eax + NAME_SIZE]
    call    print_int

    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_newline
    mov     edx, 1
    int     0x80

    ; Afficher la plus jeune (idx = edi)
    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_prefix
    mov     edx, len_prefix
    int     0x80

    mov     eax, edi
    inc     eax
    call    print_int

    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_space
    mov     edx, 1
    int     0x80

    mov     eax, edi
    mov     ecx, ENTRY_SIZE
    imul    eax, ecx
    add     eax, persons
    push    eax
    call    print_str
    pop     eax

    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_space
    mov     edx, 1
    int     0x80

    mov     eax, edi
    mov     ecx, ENTRY_SIZE
    imul    eax, ecx
    add     eax, persons
    mov     eax, [eax + NAME_SIZE]
    call    print_int

    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_newline
    mov     edx, 1
    int     0x80

    jmp     .extremes_done

.extremes_vide:
    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_vide
    mov     edx, len_vide
    int     0x80

.extremes_done:
    pop     edi
    pop     esi
    pop     edx
    pop     ecx
    pop     ebx
    pop     eax
    ret

; ============================================================
; FONCTION: age_moyen
; Affiche la moyenne d'âge et la liste des âges entre ()
; ============================================================
age_moyen:
    push    eax
    push    ebx
    push    ecx
    push    edx
    push    esi
    push    edi

    ; Afficher en-tête
    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_moyen
    mov     edx, len_moyen
    int     0x80

    mov     esi, [nb_persons]
    cmp     esi, 0
    je      .moyen_vide

    ; Calculer la somme des âges
    mov     eax, 0                     ; somme = 0
    mov     edi, 0                     ; index = 0
.sum_loop:
    cmp     edi, esi
    jge     .sum_done
    push    eax
    mov     eax, edi
    mov     ecx, ENTRY_SIZE
    imul    eax, ecx
    add     eax, persons
    mov     ecx, [eax + NAME_SIZE]     ; age courant
    pop     eax
    add     eax, ecx                   ; somme += age
    inc     edi
    jmp     .sum_loop
.sum_done:
    ; eax = somme totale, esi = nb_persons
    ; Diviser: moyenne = somme / nb_persons
    mov     edx, 0                     ; edx:eax = dividende (32-bit)
    mov     ecx, esi                   ; diviseur = nb_persons
    idiv    ecx                        ; eax = quotient (moyenne)

    ; Afficher la moyenne
    push    eax                        ; sauver moyenne
    call    print_int
    pop     eax

    ; Afficher espace
    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_space
    mov     edx, 1
    int     0x80

    ; Afficher "("
    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_open_par
    mov     edx, 1
    int     0x80

    ; Afficher chaque âge séparé par des espaces
    mov     edi, 0
.print_ages:
    cmp     edi, esi
    jge     .ages_done

    mov     eax, edi
    mov     ecx, ENTRY_SIZE
    imul    eax, ecx
    add     eax, persons
    mov     eax, [eax + NAME_SIZE]     ; age
    call    print_int

    ; Espace entre les ages (sauf le dernier)
    mov     eax, edi
    inc     eax
    cmp     eax, esi
    jge     .no_space
    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_space
    mov     edx, 1
    int     0x80
.no_space:
    inc     edi
    jmp     .print_ages

.ages_done:
    ; Afficher ")\n"
    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_close_par
    mov     edx, 2
    int     0x80

    jmp     .moyen_done

.moyen_vide:
    mov     eax, 4
    mov     ebx, 1
    mov     ecx, msg_vide
    mov     edx, len_vide
    int     0x80

.moyen_done:
    pop     edi
    pop     esi
    pop     edx
    pop     ecx
    pop     ebx
    pop     eax
    ret

; ============================================================
; FONCTION: print_int
; Affiche l'entier dans EAX en decimal
; Utilise num_buf comme buffer temporaire
; ============================================================
print_int:
    push    eax
    push    ebx
    push    ecx
    push    edx
    push    edi

    mov     edi, num_buf               ; pointeur vers buffer
    add     edi, 11                    ; aller à la fin du buffer
    mov     byte [edi], 0              ; terminer par null

    cmp     eax, 0                     ; cas spécial: 0
    jne     .pi_nonzero
    dec     edi
    mov     byte [edi], '0'            ; stocker '0'
    jmp     .pi_print

.pi_nonzero:
    mov     ebx, 10                    ; base 10

.pi_loop:
    cmp     eax, 0
    je      .pi_print
    mov     edx, 0                     ; edx:eax = dividende
    idiv    ebx                        ; eax = quotient, edx = reste
    add     edx, '0'                   ; convertir en ASCII
    dec     edi                        ; reculer dans le buffer
    mov     [edi], dl                  ; stocker le chiffre
    jmp     .pi_loop

.pi_print:
    ; Calculer la longueur de la chaîne
    mov     eax, num_buf
    add     eax, 12                    ; fin+1 du buffer
    sub     eax, edi                   ; longueur = fin - edi
    dec     eax                        ; ne pas compter le null

    mov     edx, eax                   ; longueur
    mov     ecx, edi                   ; pointeur
    mov     eax, 4                     ; syscall write
    mov     ebx, 1                     ; stdout
    int     0x80

    pop     edi
    pop     edx
    pop     ecx
    pop     ebx
    pop     eax
    ret

; ============================================================
; FONCTION: print_str
; Affiche la chaîne dont l'adresse est dans EAX (terminée par 0)
; ============================================================
print_str:
    push    eax
    push    ebx
    push    ecx
    push    edx
    push    esi

    mov     esi, eax                   ; esi = début de la chaîne
    mov     ecx, 0                     ; compteur de longueur

.ps_len:
    mov     al, [esi + ecx]            ; lire octet
    cmp     al, 0                      ; fin de chaîne ?
    je      .ps_print
    inc     ecx
    jmp     .ps_len

.ps_print:
    cmp     ecx, 0                     ; chaîne vide ?
    je      .ps_done
    mov     edx, ecx                   ; longueur
    mov     ecx, esi                   ; adresse
    mov     eax, 4                     ; syscall write
    mov     ebx, 1                     ; stdout
    int     0x80

.ps_done:
    pop     esi
    pop     edx
    pop     ecx
    pop     ebx
    pop     eax
    ret