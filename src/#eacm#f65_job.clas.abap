**********************************************************************
*zprim-belnr
*zprim-budat
*Sono i campi relativi alla fattura agente e cioè i dati del
"documento relativo al match

*zprim-ibelnr
"è il numero di documento che ho generato per il giroconto

*zprim-zcont = 'C' facsimile contabilizzato, nel caso Bosch per il quale
"è stato generato il giroconto.
*Superfluo in quando la valorizzazione di ibelnr già lo conferma

*zprim-zrich precedentemente utilizzato per abilitarlo alla contabilizzazione
*oggi indica che lo sblocco al pagamento del documento di match è avvenuto
**********************************************************************

CLASS /eacm/f65_job DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    " Bozza per sistemi che espongono IF_APJ_RT_RUN.
    " Tipi locali provvisori: sostituire con i tipi del modello applicativo.
    INTERFACES if_apj_rt_run.

    "! <p class="shorttext synchronized">Tolleranza</p>
    DATA gv_tolleranza TYPE i VALUE 0.

    TYPES:
      BEGIN OF ty_facsimile,
*        facsimile_id TYPE c LENGTH 40,
*        company_code TYPE c LENGTH 4,
*        supplier     TYPE c LENGTH 10,
*        assignment   TYPE c LENGTH 18,
*        period       TYPE n LENGTH 6,
*        special_gl   TYPE c LENGTH 1,
*        currency     TYPE c LENGTH 5,
*        total_amount TYPE decfloat34,
*        base_amount  TYPE decfloat34,
        bukrs     TYPE /eacm/zprim-bukrs,
        gjahr     TYPE /eacm/zprim-gjahr,
        zidfs     TYPE /eacm/zprim-zidfs,
        zamcf     TYPE /eacm/zprim-zamcf,
        zcdaz     TYPE /eacm/zprim-zcdaz,
        lifnr     TYPE /eacm/zprim-lifnr,
        znzag     TYPE /eacm/zprim-znzag,
        zcont     TYPE /eacm/zprim-zcont,
        zrich     TYPE /eacm/zprim-zrich,
        zanticipo TYPE /eacm/zprim-zanticipo,
        waerk     TYPE /eacm/zprim-waerk,
        ztotfs    TYPE /eacm/zprim-ztotfs,
        zimprv    TYPE /eacm/zprim-zimprv,
        zimran    TYPE /eacm/zprim-zimran,
        belnr     TYPE /eacm/zprim-belnr,
*        bldat     TYPE /eacm/zprim-bldat,
        budat     TYPE /eacm/zprim-budat,
        ibelnr    TYPE /eacm/zprim-ibelnr,
      END OF ty_facsimile,
      tt_facsimiles TYPE STANDARD TABLE OF ty_facsimile WITH KEY bukrs gjahr zidfs,

      BEGIN OF ty_document_key,
        company_code TYPE c LENGTH 4,
        fiscal_year  TYPE n LENGTH 4,
        document_no  TYPE c LENGTH 10,
        item_no      TYPE n LENGTH 3,
      END OF ty_document_key,

      BEGIN OF ty_match_result,
        match_count   TYPE i,
        document      TYPE ty_document_key,
        currency      TYPE c LENGTH 5,
        amount        TYPE decfloat34,
        document_date TYPE d,
        posting_date  TYPE d,
      END OF ty_match_result,

*      BEGIN OF ty_amount_check,
*        exact_match      TYPE abap_bool,
*        posting_allowed  TYPE abap_bool,
*        difference       TYPE decfloat34,
*        decision_pending TYPE abap_bool,
*      END OF ty_amount_check,

*      BEGIN OF ty_processing_result,
*        facsimile_id      TYPE c LENGTH 40,
*        posting_document  TYPE ty_document_key,
*        posting_created   TYPE abap_bool,
*        unblock_confirmed TYPE abap_bool,
*        state_saved       TYPE abap_bool,
*      END OF ty_processing_result,

      BEGIN OF ty_log_entry,
        sequence_no  TYPE i,
        logged_at    TYPE timestampl,
        facsimile_id TYPE c LENGTH 40,
        competence   TYPE /eacm/zprim-zamcf,
        step         TYPE c LENGTH 30,
        severity     TYPE c LENGTH 1,
        document     TYPE ty_document_key,
        message      TYPE string,
      END OF ty_log_entry,
      tt_log_entries TYPE STANDARD TABLE OF ty_log_entry WITH EMPTY KEY.

    CONSTANTS:
      BEGIN OF severity,
        info    TYPE c LENGTH 1 VALUE 'I',
        warning TYPE c LENGTH 1 VALUE 'W',
        error   TYPE c LENGTH 1 VALUE 'E',
      END OF severity.

    TYPES: BEGIN OF ty_mismatch,
             zidfs    TYPE /eacm/zprim-zidfs,
             zamcf    TYPE /eacm/zprim-zamcf,
             ztotfs   TYPE /eacm/zprim-ztotfs,
             document TYPE /eacm/zprim-ibelnr,
             amount   TYPE /eacm/zimprv,
             budat    TYPE /eacm/zprim-budat,
             waerk    TYPE /eacm/zprim-waerk,
           END OF ty_mismatch,
           tt_mismatch TYPE STANDARD TABLE OF ty_mismatch.

    METHODS run.

    " Da richiamare dall'azione nella videata di dettaglio.
    " Il metodo non comporta automaticamente una forzatura dei controlli.
    METHODS run_manual
      IMPORTING iv_facsimile_id TYPE /eacm/zidfs
                iv_competence   TYPE /eacm/zamcf.

    METHODS get_log
      RETURNING VALUE(rt_log) TYPE tt_log_entries.

    " Oggetto e sotto-oggetto devono esistere nel sistema SAP.
    " Restituisce FALSE se il salvataggio fallisce; dettaglio in GET_LOG.
    METHODS save_application_log
      IMPORTING
                iv_object        TYPE csequence
                iv_subobject     TYPE csequence
                iv_assign_to_job TYPE abap_bool DEFAULT abap_false
      RETURNING VALUE(rv_saved)  TYPE abap_bool.

**********************************************************************
  PRIVATE SECTION.
    DATA mt_log TYPE tt_log_entries.
    DATA mo_lock TYPE REF TO if_abap_lock_object.
    DATA gt_mismatch TYPE tt_mismatch.

*    CONSTANTS: BEGIN OF parameters,
*                 document_type       TYPE c LENGTH 2 VALUE 'AU',
*                 tax_code            TYPE mwskz VALUE 'KZ',
*
*                 special_gl_supplier TYPE c LENGTH 1 VALUE 'R',
*                 special_gl_advance  TYPE c LENGTH 1 VALUE 'L',
*               END OF parameters.

    METHODS extract_facsimiles
      IMPORTING iv_facsimile_id      TYPE /eacm/zidfs OPTIONAL
                iv_competence        TYPE /eacm/zamcf OPTIONAL
      RETURNING VALUE(rt_facsimiles) TYPE tt_facsimiles.

    METHODS process_facsimile
      IMPORTING is_facsimile TYPE ty_facsimile.

    METHODS lock_facsimile
      IMPORTING is_facsimile     TYPE ty_facsimile
      RETURNING VALUE(rv_locked) TYPE abap_bool.

    METHODS unlock_facsimile
      IMPORTING is_facsimile TYPE ty_facsimile.

*    METHODS read_processing_state
*      IMPORTING is_facsimile     TYPE ty_facsimile
*      RETURNING VALUE(rs_result) TYPE ty_processing_result.

    METHODS find_accounting_match
      IMPORTING is_facsimile    TYPE ty_facsimile
      RETURNING VALUE(rs_match) TYPE ty_match_result.

    METHODS read_period_facsimiles
      IMPORTING is_facsimile         TYPE ty_facsimile
      RETURNING VALUE(rt_facsimiles) TYPE tt_facsimiles.

*    METHODS evaluate_amounts
*      IMPORTING
*                is_facsimile         TYPE ty_facsimile
*                is_match             TYPE ty_match_result
*                it_period_facsimiles TYPE tt_facsimiles
*      RETURNING VALUE(rs_check)      TYPE ty_amount_check.

    METHODS create_transfer_posting
      IMPORTING

        is_match     TYPE ty_match_result
*                is_check         TYPE ty_amount_check
      CHANGING
        cs_facsimile TYPE ty_facsimile.
*      RETURNING VALUE(rs_result) TYPE ty_processing_result.

    METHODS unblock_matched_document
      IMPORTING is_match            TYPE ty_match_result
      CHANGING  cs_facsimile        TYPE ty_facsimile
      RETURNING VALUE(rv_confirmed) TYPE abap_bool.

    METHODS update_facsimile
      IMPORTING
                is_facsimile    TYPE ty_facsimile
*                is_result       TYPE ty_processing_result
      RETURNING VALUE(rv_saved) TYPE abap_bool.

*    METHODS handle_difference
*      IMPORTING
*        is_facsimile TYPE ty_facsimile
*        is_match     TYPE ty_match_result
*        is_check     TYPE ty_amount_check.

    METHODS add_log
      IMPORTING
        iv_step         TYPE csequence
        iv_severity     TYPE c
        iv_message      TYPE string
        iv_facsimile_id TYPE /eacm/zidfs OPTIONAL
        iv_competence   TYPE /eacm/zamcf OPTIONAL
        is_document     TYPE ty_document_key OPTIONAL.
    METHODS send_mail.
    METHODS build_html
      RETURNING
        VALUE(rv_html) TYPE string.
ENDCLASS.



CLASS /eacm/f65_job IMPLEMENTATION.


  METHOD if_apj_rt_run~execute.

    run( ).
    " TODO: dopo la configurazione dell'oggetto log, richiamare:
    " DATA(saved) = save_application_log(
    "   iv_object = 'ZFACSIMILE' iv_subobject = 'PROCESS'
    "   iv_assign_to_job = abap_true ).
    " Gestire saved = abap_false secondo la politica di errore del job.
    " Per schedulare servono anche Job Catalog Entry e Job Template.
  ENDMETHOD.


  METHOD run.
    CLEAR mt_log.
    add_log( iv_step = 'START' iv_severity = severity-info
             iv_message = `Avvio elaborazione facsimili` ).

    DATA(facsimiles) = extract_facsimiles( ).
    add_log( iv_step = 'EXTRACTION' iv_severity = severity-info
             iv_message = |Facsimili selezionati: { lines( facsimiles ) }| ).

    CLEAR gt_mismatch[].

    LOOP AT facsimiles INTO DATA(facsimile).
      process_facsimile( facsimile ).
    ENDLOOP.

    send_mail( ).

    add_log( iv_step = 'END' iv_severity = severity-info
             iv_message = `Fine elaborazione` ).
  ENDMETHOD.


  METHOD run_manual.
    CLEAR mt_log.
    add_log( iv_step = 'MANUAL' iv_severity = severity-info
             iv_facsimile_id = iv_facsimile_id
             iv_competence = iv_competence
             iv_message = `Richiesta manuale di elaborazione` ).

    IF iv_facsimile_id IS INITIAL OR iv_competence IS INITIAL.
      add_log( iv_step = 'MANUAL' iv_severity = severity-error
               iv_message = `Identificativo facsimile/competenza obbligatorio` ).
      RETURN.
    ENDIF.

    DATA(facsimiles) = extract_facsimiles(
      iv_facsimile_id = iv_facsimile_id
      iv_competence = iv_competence ).
    IF lines( facsimiles ) <> 1.
      add_log( iv_step = 'MANUAL' iv_severity = severity-warning
               iv_facsimile_id = iv_facsimile_id
               iv_competence = iv_competence
               iv_message = `Selezione manuale non univoca o facsimile non elaborabile` ).
      RETURN.
    ENDIF.

    process_facsimile( facsimiles[ 1 ] ).
  ENDMETHOD.


  METHOD extract_facsimiles.
    " TODO: selezionare non contabilizzati e contabilizzati con sblocco da riprendere.
    " In manuale filtrare per ID, mantenendo controlli e autorizzazioni.
    " La bozza restituisce una tabella vuota.
    CLEAR rt_facsimiles[].

    DATA lr_zidfs TYPE RANGE OF /eacm/zprim-zidfs.
    DATA lr_zamcf TYPE RANGE OF /eacm/zprim-zamcf.
    CLEAR: lr_zidfs, lr_zamcf.
    IF iv_facsimile_id IS NOT INITIAL.
      lr_zidfs = VALUE #( ( sign = 'I' option = 'EQ' low = iv_facsimile_id high = '' ) ).
    ENDIF.
    IF iv_competence IS NOT INITIAL.
      lr_zamcf = VALUE #( ( sign = 'I' option = 'EQ' low = iv_competence high = '' ) ).
    ELSE.
      lr_zamcf = VALUE #( ( sign = 'I' option = 'GT' low = '202609' high = '' ) ).
    ENDIF.

    SELECT FROM /eacm/zprim
    FIELDS bukrs, gjahr, zidfs, zamcf, zcdaz, lifnr, znzag, zanticipo, waerk, zimprv, ztotfs, zimran
    WHERE zidfs IN  @lr_zidfs
    AND zamcf IN @lr_zamcf
    AND (
        zcont = @space "non contabilizzato
*        OR zrich = @abap_false "documento di match: pagamento non sbloccato
    )
    INTO CORRESPONDING FIELDS OF TABLE @rt_facsimiles.

  ENDMETHOD.


  METHOD process_facsimile.

    DATA(ls_facsimile) = is_facsimile.

    add_log(
        iv_step         = 'PROCESS_FACSIMILE'
        iv_severity     = severity-info
        iv_message = 'Start'
        iv_facsimile_id = is_facsimile-zidfs
        iv_competence   = is_facsimile-zamcf
*              is_document     =
    ).

    " TODO: implementare l'orchestrazione, con eccezioni applicative tipizzate.
    " 1. LOCK_FACSIMILE e rilettura dello stato sotto lock.
    IF lock_facsimile( is_facsimile ) = abap_false.
      add_log( iv_step = 'PROCESS' iv_severity = severity-warning
         iv_facsimile_id = is_facsimile-zidfs
         iv_competence = is_facsimile-zamcf
         iv_message = `Facsimile bloccato da un altro processo` ).
      RETURN.
    ENDIF.

    " 2. READ_PROCESSING_STATE per evitare giroconti duplicati.
    " 3. FIND_ACCOUNTING_MATCH: assente / univoco / ambiguo.
    DATA(ls_match) = find_accounting_match( is_facsimile ).

    IF ls_match-document IS INITIAL.
      RETURN.
    ENDIF.

    ls_facsimile-belnr = ls_match-document.
*    ls_facsimile-bldat = ls_match-document_date.
    ls_facsimile-budat = ls_match-posting_date.

    " 4. READ_PERIOD_FACSIMILES e EVALUATE_AMOUNTS.
    " 5. CREATE_TRANSFER_POSTING solo se ammesso e non gia' esistente.
    create_transfer_posting(
      EXPORTING
        is_match     = ls_match
*        is_check     =
      CHANGING
        cs_facsimile = ls_facsimile
    ).

    " 6. UPDATE_FACSIMILE per memorizzare il giroconto confermato.
*    update_facsimile( ls_facsimile ).

*    " 7. UNBLOCK_MATCHED_DOCUMENT solo se importi esatti e giroconto confermato.
*    unblock_matched_document(
*          EXPORTING
*            is_match     = ls_match
*          CHANGING
*            cs_facsimile = ls_facsimile ).

    " 8. UPDATE_FACSIMILE per memorizzare lo sblocco confermato.
    update_facsimile( ls_facsimile ).

    " 9. HANDLE_DIFFERENCE secondo decisioni funzionali ancora aperte.
    " 10. UNLOCK_FACSIMILE anche in caso di errore.
    unlock_facsimile( ls_facsimile ).

    " Definire confini transazionali e recupero degli esiti incerti prima
    " di aggiungere COMMIT/ROLLBACK: dipendono dalle API e dal chiamante.
    " Il match resta nel contesto e nel log, non nei dati del facsimile.
*    add_log( iv_step = 'PROCESS' iv_severity = severity-warning
*             iv_facsimile_id = is_facsimile-zidfs
*             iv_competence = is_facsimile-zamcf
*             iv_message = `Bozza: logica applicativa non implementata` ).
  ENDMETHOD.


  METHOD lock_facsimile.
    " TODO: lock applicativo; TRUE esclusivamente se acquisito.

    rv_locked = abap_false.

    " Valori della chiave del facsimile da elaborare
    DATA ls_key TYPE /eacm/zprim.

    ls_key-client = sy-mandt.
    ls_key-bukrs  = is_facsimile-bukrs.
    ls_key-gjahr  = is_facsimile-gjahr.
    ls_key-zidfs  = is_facsimile-zidfs.

    TRY.
        IF mo_lock IS NOT BOUND.
          mo_lock = cl_abap_lock_object_factory=>get_instance(
            iv_name = '/EACM/EZPRIM' ).
        ENDIF.

        mo_lock->enqueue(
          it_parameter = VALUE #(
            ( name = 'CLIENT' value = REF #( ls_key-client ) )
            ( name = 'BUKRS'  value = REF #( ls_key-bukrs ) )
            ( name = 'GJAHR'  value = REF #( ls_key-gjahr ) )
            ( name = 'ZIDFS'  value = REF #( ls_key-zidfs ) )
          )
        ).
      CATCH cx_abap_foreign_lock INTO DATA(lx_foreign).
        add_log(
          iv_step         = 'LOCK'
          iv_severity     = severity-warning
          iv_facsimile_id = is_facsimile-zidfs
          iv_competence = is_facsimile-zamcf
          iv_message      =
            |Facsimile già bloccato da { lx_foreign->user_name }|
        ).
        RETURN.
      CATCH cx_abap_lock_failure INTO DATA(lx_lock).
        add_log(
          iv_step         = 'LOCK'
          iv_severity     = severity-error
          iv_facsimile_id = is_facsimile-zidfs
          iv_competence = is_facsimile-zamcf
          iv_message      = lx_lock->get_text( )
        ).
        RETURN.
    ENDTRY.

    " Blocco acquisito:
    rv_locked = abap_true.

    " rileggere lo stato ed elaborare il facsimile
    SELECT SINGLE FROM /eacm/zprim
    FIELDS COUNT( * )
    WHERE bukrs = @is_facsimile-bukrs
    AND gjahr = @is_facsimile-gjahr
    AND zidfs = @is_facsimile-zidfs
    AND (
        zcont = @space "non contabilizzato
        OR zrich = @abap_false "documento di match: pagamento non sbloccato
    ).
    IF sy-subrc <> 0.
      rv_locked = abap_false.
      unlock_facsimile( is_facsimile ).
    ENDIF.

  ENDMETHOD.


  METHOD unlock_facsimile.
    " TODO: rilascio del lock acquisito dalla presente elaborazione.

    IF mo_lock IS NOT BOUND.
      RETURN.
    ENDIF.

    TRY.
        DATA(lv_mandt) = sy-mandt.
        mo_lock->dequeue(
          it_parameter = VALUE #(
            ( name = 'CLIENT' value = REF #( lv_mandt ) )
            ( name = 'BUKRS'  value = REF #( is_facsimile-bukrs ) )
            ( name = 'GJAHR'  value = REF #( is_facsimile-gjahr ) )
            ( name = 'ZIDFS'  value = REF #( is_facsimile-zidfs ) )
          )
        ).

      CATCH cx_abap_lock_failure INTO DATA(lx_unlock).
        add_log(
          iv_step         = 'UNLOCK'
          iv_severity     = severity-error
          iv_facsimile_id = is_facsimile-zidfs
          iv_competence = is_facsimile-zamcf
          iv_message      = lx_unlock->get_text( )
        ).
    ENDTRY.
  ENDMETHOD.


  METHOD find_accounting_match.
    " TODO: societa', fornitore, attribuzione e controlli di eleggibilita'.
    " La riga fattura e' ordinaria; R/L riguarda il giroconto.
    " Non assumere unicita' ne' posizione 001 senza verifica.

    DATA(lv_filter) = |CompanyCode eq '{ is_facsimile-bukrs }' and |
        && |FiscalYear eq '{ is_facsimile-gjahr }' and |
        && `FinancialAccountType eq 'K' and `
        && |AssignmentReference eq '{ is_facsimile-zcdaz }{ is_facsimile-zamcf }' and |
*        && |Supplier eq '{ is_facsimile-lifnr }'|.
        && |Supplier eq '{ is_facsimile-lifnr }' and |
        && |DebitCreditCode eq 'H' and |
        && |SpecialGLCode eq ''|.

    TRY.
        DATA(lo_api_acc) = NEW /eacm/cl_api_acct_doc_read( ).
        DATA(lt_documents) = lo_api_acc->read_by_custom_filter( lv_filter ).
      CATCH /eacm/cx_api_error INTO DATA(lo_api_error).
        "handle exception
        add_log(
          iv_step         = 'FIND_ACCOUNTING_MATCH'
          iv_severity     = severity-error
          iv_message      = lo_api_error->get_text(  )
          iv_facsimile_id = is_facsimile-zidfs
          iv_competence   = is_facsimile-zamcf
*          is_document     =
        ).
      CLEANUP.
        lo_api_acc->close( ). CLEAR lo_api_acc.
    ENDTRY.

    CLEAR rs_match.

    LOOP AT lt_documents INTO DATA(ls_document)
    WHERE transaction_currency = is_facsimile-waerk.
*        AmountInCompanyCodeCurrency    TYPE string,
*        CompanyCodeCurrency            TYPE string,
*        AmountInTransactionCurrency    TYPE string,
*        TransactionCurrency            TYPE string,
      rs_match-match_count += 1.
*      IF ls_document-debit_credit_code = 'H'. "non è uno storno o una nota debito
        DATA(lv_delta) = CONV decfloat34( is_facsimile-ztotfs ) + CONV decfloat34( ls_document-amount_in_trans_currency ).
        IF lv_delta <= gv_tolleranza.
          rs_match-document = ls_document-accounting_document.
          rs_match-currency = ls_document-transaction_currency.
          rs_match-amount = ls_document-amount_in_trans_currency.
          rs_match-document_date = ls_document-document_date.
          rs_match-posting_date = ls_document-posting_date.
        ELSE.
          APPEND VALUE ty_mismatch(
          zidfs    = is_facsimile-zidfs
          zamcf    = is_facsimile-zamcf
          ztotfs   = is_facsimile-ztotfs
          document = ls_document-accounting_document
          amount   = ls_document-amount_in_trans_currency
          budat    = ls_document-posting_date
          waerk    = ls_document-transaction_currency
          ) TO gt_mismatch.
        ENDIF.
*      ENDIF.
    ENDLOOP.

    IF rs_match-match_count <> 0 AND rs_match-document IS INITIAL.
      add_log(
        iv_step         = 'FIND_ACCOUNTING_MATCH'
        iv_severity     = severity-error
        iv_message      = |'Nessuna corrispondeza con il documento { ls_document-accounting_document }'|
        iv_facsimile_id = is_facsimile-zidfs
        iv_competence   = is_facsimile-zamcf
*          is_document     =
      ).
    ELSEIF rs_match-match_count = 0.
      add_log(
        iv_step         = 'FIND_ACCOUNTING_MATCH'
        iv_severity     = severity-error
        iv_message      = |'Nessun match'|
        iv_facsimile_id = is_facsimile-zidfs
        iv_competence   = is_facsimile-zamcf
*          is_document     =
      ).
    ENDIF.

  ENDMETHOD.


  METHOD read_period_facsimiles.
    " TODO: recuperare facsimili correlati e importi gia' attribuiti.
    " Definire la cardinalita' fattura/facsimili e la gestione per gruppo.
  ENDMETHOD.


  METHOD create_transfer_posting.
    " TODO: costruire e registrare il giroconto con API supportata.
    " Gestire R, L e recupero anticipi secondo configurazione confermata.
    " POSTING_CREATED = TRUE solo a registrazione SAP confermata.
    DATA ls_request TYPE /eacm/cl_eacm_journal_post_api=>ty_request.

**********************************************************************

    SELECT SINGLE FROM /eacm/zpraa
    FIELDS ztpag
    WHERE zcdaz = @cs_facsimile-zcdaz
    INTO @DATA(lv_ztpag).

    SELECT SINGLE FROM /eacm/zprsp
    FIELDS zcppm, zcppm_cs, zcpan, zcpan_cs, mwskz
    WHERE bukrs = @cs_facsimile-bukrs
    AND ztpag = @lv_ztpag
    AND waerk = @cs_facsimile-waerk
    INTO @DATA(ls_parameters).

    SELECT SINGLE FROM /eacm/zpr29
    FIELDS blart
    WHERE bukrs = @cs_facsimile-bukrs
    AND znzag = @cs_facsimile-znzag
    INTO @DATA(lv_blart).

    "Profit center
    DATA(lv_vkorg) = COND string(
      WHEN strlen( cs_facsimile-zcdaz ) >= 4
      THEN substring( val = cs_facsimile-zcdaz
                      off = strlen( cs_facsimile-zcdaz ) - 4 )
      ELSE cs_facsimile-zcdaz
    ).
    SELECT SINGLE FROM /eacm/zpr13
    FIELDS kostl, prctr
    WHERE vkorg = @lv_vkorg
    AND zcdaz = @cs_facsimile-zcdaz
    INTO @DATA(ls_zpr13).
    IF sy-subrc <> 0.
      SELECT SINGLE FROM /eacm/zpr13
      FIELDS kostl, prctr
      WHERE vkorg = @lv_vkorg
      INTO @ls_zpr13.
    ENDIF.

    CLEAR ls_request.
    ls_request-company_code = cs_facsimile-bukrs.
    ls_request-document_date = cl_abap_context_info=>get_system_date( ).
    ls_request-posting_date = cl_abap_context_info=>get_system_date( ).
    ls_request-accounting_document_type = lv_blart.
*    ls_request-original_reference_document = is_cont-xblnr.
*    ls_request-document_header_text = |ENASARCO { is_cont-zcdaz }|.
    ls_request-created_by_user = cl_abap_context_info=>get_user_technical_name( ).


    DATA lv_account TYPE /eacm/cl_eacm_journal_post_api=>ty_gl_item-gl_account.
    DATA lv_special_gl TYPE /eacm/cl_eacm_journal_post_api=>ty_gl_item-special_gl_code.

    IF cs_facsimile-zanticipo = abap_true.
      lv_account = ls_parameters-zcpan.
      lv_special_gl = ls_parameters-zcpan_cs.
    ELSE.
      lv_account = ls_parameters-zcppm.
      lv_special_gl = ls_parameters-zcppm_cs.
    ENDIF.

    APPEND VALUE /eacm/cl_eacm_journal_post_api=>ty_gl_item(
      gl_account        = cs_facsimile-lifnr
      amount            = cs_facsimile-zimprv
      currency_code     = cs_facsimile-waerk
      debit_credit_code = 'S'
      assignment_ref    = |{ cs_facsimile-zcdaz }{ cs_facsimile-zamcf }|
      supplier = cs_facsimile-lifnr
      special_gl_code = lv_special_gl
*      tax_code = ls_parameters-mwskz
*      profit_center = ls_zpr13-prctr
      ) TO ls_request-items.

    APPEND VALUE /eacm/cl_eacm_journal_post_api=>ty_gl_item(
      gl_account        = lv_account
      amount            = cs_facsimile-zimprv
      currency_code     = cs_facsimile-waerk
      debit_credit_code = 'H'
      assignment_ref    = |{ cs_facsimile-zcdaz }{ cs_facsimile-zamcf }|
      tax_code = ls_parameters-mwskz
      profit_center = ls_zpr13-prctr
      ) TO ls_request-items.

    IF cs_facsimile-zimran IS NOT INITIAL.
      "anticipi
      lv_account = ls_parameters-zcpan.
      lv_special_gl = ls_parameters-zcpan_cs.
      APPEND VALUE /eacm/cl_eacm_journal_post_api=>ty_gl_item(
        gl_account        = cs_facsimile-lifnr
        amount            = abs( cs_facsimile-zimran )
        currency_code     = cs_facsimile-waerk
        debit_credit_code = 'H'
        assignment_ref    = |{ cs_facsimile-zcdaz }{ cs_facsimile-zamcf }|
        supplier = cs_facsimile-lifnr
        special_gl_code = lv_special_gl
*        tax_code = ls_parameters-mwskz
*        profit_center = ls_zpr13-prctr
        ) TO ls_request-items.

      APPEND VALUE /eacm/cl_eacm_journal_post_api=>ty_gl_item(
        gl_account        = lv_account
        amount            = abs( cs_facsimile-zimran )
        currency_code     = cs_facsimile-waerk
        debit_credit_code = 'S'
        assignment_ref    = |{ cs_facsimile-zcdaz }{ cs_facsimile-zamcf }|
        tax_code = ls_parameters-mwskz
        profit_center = ls_zpr13-prctr
        ) TO ls_request-items.
    ENDIF.

**********************************************************************
    DATA(ls_response) = NEW /eacm/cl_eacm_journal_post_api( )->post_journal_entry( ls_request ).

    IF ls_response-success = abap_true.
      DATA ls_document TYPE ty_document_key.
      ls_document-company_code = '9730'.
      ls_document-fiscal_year = ls_response-fiscal_year.
      ls_document-document_no = ls_response-accounting_document.
      add_log(
        iv_step         = 'CREATE_TRANSFER_POSTING'
        iv_severity     = severity-info
        iv_message      = |'Registrato documento'|
        iv_facsimile_id = cs_facsimile-zidfs
        iv_competence   = cs_facsimile-zamcf
        is_document     = ls_document
      ).
      cs_facsimile-ibelnr = ls_response-accounting_document.
    ELSE.
      add_log(
        iv_step         = 'CREATE_TRANSFER_POSTING'
        iv_severity     = severity-error
        iv_message      = ls_response-message_text
        iv_facsimile_id = cs_facsimile-zidfs
        iv_competence   = cs_facsimile-zamcf
      ).
      LOOP AT ls_response-message_details INTO DATA(ls_message).
        add_log(
          iv_step         = 'CREATE_TRANSFER_POSTING'
          iv_severity     = severity-error
          iv_message      = ls_message
          iv_facsimile_id = cs_facsimile-zidfs
          iv_competence   = cs_facsimile-zamcf
        ).
      ENDLOOP.
    ENDIF.

  ENDMETHOD.


  METHOD unblock_matched_document.
    " TODO: rimuovere il blocco tramite API supportata, verificando l'esito.
    " Distinguere documento gia' sbloccato e blocchi non rimovibili dal processo.
  ENDMETHOD.


  METHOD update_facsimile.
    " TODO: salvare societa'/esercizio/documento del giroconto e stato sblocco.
    " Non salvare la chiave del documento di match nella tabella facsimile.
    " RV_SAVED = TRUE esclusivamente a persistenza confermata.
    CLEAR rv_saved.

    IF is_facsimile-ibelnr IS NOT INITIAL.
      UPDATE /eacm/zprim
      SET belnr = @is_facsimile-belnr,
*          bldat = @is_facsimile-bldat,
          budat = @is_facsimile-budat,
          ibelnr = @is_facsimile-ibelnr,
          zcont = 'C',
          zrich = @is_facsimile-zrich
          WHERE bukrs = @is_facsimile-bukrs
          AND gjahr = @is_facsimile-gjahr
          AND zidfs = @is_facsimile-zidfs.
      IF sy-subrc = 0.
        rv_saved = abap_true.
        add_log(
          iv_step         = 'UPDATE_FACSIMILE'
          iv_severity     = severity-info
          iv_message      = |Aggiornato facsimile|
          iv_facsimile_id = is_facsimile-zidfs
          iv_competence   = is_facsimile-zamcf
*          is_document     =
        ).
      ELSE.
        MESSAGE ID sy-msgid TYPE sy-msgty NUMBER sy-msgno
            INTO FINAL(mtext)
            WITH sy-msgv1 sy-msgv2 sy-msgv3 sy-msgv4.

        add_log(
          iv_step         = 'UPDATE_FACSIMILE'
          iv_severity     = severity-error
          iv_message      = mtext
          iv_facsimile_id = is_facsimile-zidfs
          iv_competence   = is_facsimile-zamcf
*          is_document     =
        ).
      ENDIF.
    ENDIF.
  ENDMETHOD.


  METHOD add_log.
    DATA logged_at TYPE timestampl.
    GET TIME STAMP FIELD logged_at.
    APPEND VALUE #(
      sequence_no  = lines( mt_log ) + 1
      logged_at    = logged_at
      facsimile_id = iv_facsimile_id
      competence   = iv_competence
      step         = iv_step
      severity     = iv_severity
      document     = is_document
      message      = iv_message ) TO mt_log.
  ENDMETHOD.


  METHOD get_log.
    rt_log = mt_log.
  ENDMETHOD.


  METHOD save_application_log.
    rv_saved = abap_false.
    IF iv_object IS INITIAL OR iv_subobject IS INITIAL.
      add_log( iv_step = 'SAVE_LOG' iv_severity = severity-error
               iv_message = `Oggetto e sotto-oggetto Application Log obbligatori` ).
      RETURN.
    ENDIF.

    TRY.
        DATA(application_log) = cl_bali_log=>create_with_header(
          header = cl_bali_header_setter=>create(
            object = CONV #( iv_object )
            subobject = CONV #( iv_subobject ) ) ).

        LOOP AT mt_log INTO DATA(entry).
          DATA(log_severity) = SWITCH #( entry-severity
            WHEN severity-error THEN if_bali_constants=>c_severity_error
            WHEN severity-warning THEN if_bali_constants=>c_severity_warning
            ELSE if_bali_constants=>c_severity_information ).

          " Il log in memoria conserva il messaggio integrale.
          " La rappresentazione BALI dipende dalla lunghezza del testo supportato.
          DATA(text) = |{ entry-sequence_no } { entry-logged_at } | &&
            |[{ entry-step }] Facsimile={ entry-facsimile_id } | &&
            |SAP={ entry-document-company_code }/| &&
            |{ entry-document-fiscal_year }/| &&
            |{ entry-document-document_no }/| &&
            |{ entry-document-item_no } { entry-message }|.

          application_log->add_item(
            item = cl_bali_free_text_setter=>create(
              severity = log_severity text = CONV #( text ) ) ).
        ENDLOOP.

        " Connessione separata per il log; non conferma operazioni contabili.
        cl_bali_log_db=>get_instance( )->save_log_2nd_db_connection(
          log = application_log
          assign_to_current_appl_job = iv_assign_to_job ).
        rv_saved = abap_true.

      CATCH cx_bali_runtime INTO DATA(log_error).
        add_log( iv_step = 'SAVE_LOG' iv_severity = severity-error
                 iv_message = log_error->get_text( ) ).
    ENDTRY.
  ENDMETHOD.

  METHOD send_mail.

    IF gt_mismatch[] IS INITIAL.
      add_log( iv_step = 'SEND_MAIL' iv_severity = severity-info
               iv_message = 'Nessuna corrispondenze errata' ).
      RETURN.
    ELSE.
      add_log( iv_step = 'SEND_MAIL' iv_severity = severity-info
               iv_message = |Corrispondenze errate: { lines( gt_mismatch ) }| ).
    ENDIF.

    SELECT SINGLE
       send_mode,
       recipient,
       sender,
       subject_prefix
    FROM /eacm/a24mailc
    WHERE config_id = 'GIROCONTO'
    AND active = @abap_true
    INTO @DATA(ls_config).
    IF sy-subrc <> 0.
      add_log( iv_step = 'SEND_MAIL' iv_severity = severity-warning
               iv_message = 'Configurazione per invio mail GIROCONTO mancante' ).
      RETURN.
    ENDIF.

**********************************************************************
    TRY.
        DATA(lo_mail) =
          cl_bcs_mail_message=>create_instance( ).

        IF ls_config-sender IS NOT INITIAL.
          lo_mail->set_sender( CONV #( ls_config-sender ) ).
        ENDIF.


        DATA lt_recipients TYPE STANDARD TABLE OF string
                           WITH EMPTY KEY.
        DATA(lv_recipients) = CONV string( ls_config-recipient ).

        SPLIT lv_recipients AT ';'
          INTO TABLE lt_recipients.

        DATA lv_recipient_count TYPE i.

        LOOP AT lt_recipients INTO DATA(lv_recipient).

          " Elimina eventuali spazi intorno all'indirizzo
          CONDENSE lv_recipient.

          IF lv_recipient IS INITIAL.
            CONTINUE.
          ENDIF.

          lo_mail->add_recipient(
            CONV #( lv_recipient )
          ).

          lv_recipient_count += 1.

        ENDLOOP.

        IF lv_recipient_count = 0.
          add_log( iv_step = 'SEND_MAIL' iv_severity = severity-warning
                   iv_message = 'Nessun destinatario email GIROCONTO configurato' ).
          RETURN.
        ENDIF.

        DATA(lv_prefix) = COND string(
          WHEN ls_config-subject_prefix IS INITIAL
          THEN `[EACM GIROCONTO]`
          ELSE CONV string( ls_config-subject_prefix ) ).
        DATA(lv_subject) = |{ lv_prefix } - corrispondenze errate|.
        lo_mail->set_subject( CONV #( lv_subject ) ).


        DATA(lv_html) = build_html( ).

        lo_mail->set_main(
          cl_bcs_mail_textpart=>create_text_html(
            lv_html ) ).

        DATA(lo_status_monitor) = lo_mail->send( ).

        lo_status_monitor->get_email_status(
          IMPORTING
            es_mail_status         = DATA(ls_mail_status)
            et_recipients_statuses = DATA(lt_statuses) ).

        " Controllo esito generale
        IF ls_mail_status-send_status <> 'S'.

          add_log(
            iv_step     = 'SEND_MAIL'
            iv_severity = COND #(
              WHEN ls_mail_status-send_status = 'E'
              THEN severity-error
              ELSE severity-warning )
            iv_message  = |Invio email GIROCONTO - | &&
                          |{ ls_mail_status-status_message }| ).

        ENDIF.

        " Controllo esito per singolo destinatario
        LOOP AT lt_statuses INTO DATA(ls_status)
                            WHERE status <> 'S'.
          add_log(
            iv_step     = 'SEND_MAIL'
            iv_severity = COND #(
              WHEN ls_status-status = 'E'
              THEN severity-error
              ELSE severity-warning )
            iv_message  = |Destinatario { ls_status-recipient } | &&
                          |Stato { ls_status-status } - | &&
                          |{ ls_status-status_response }| ).
        ENDLOOP.

      CATCH cx_bcs_mail INTO DATA(lx_mail).
        add_log( iv_step = 'SEND_MAIL' iv_severity = severity-error
                 iv_message = lx_mail->get_text( ) ).
    ENDTRY.

  ENDMETHOD.


  METHOD build_html.

    " Formattazione intestazione colonne
    CONSTANTS c_th TYPE string VALUE
      `<th scope="col" style="border:1px solid #b8cbdc;padding:9px;background-color:#e8f1fa;color:#163957;text-align:left;">`.

    " Formattazione celle
    CONSTANTS c_td TYPE string VALUE
      `<td style="border:1px solid #cbd6e0;padding:8px;">`.

    " Formattazione celle numeriche
    CONSTANTS c_num TYPE string VALUE
      `<td style="border:1px solid #cbd6e0;padding:8px;text-align:right;white-space:nowrap;">`.

    " Formato italiano per importi e date
    CONSTANTS c_it TYPE c LENGTH 3 VALUE 'IT'.

    DATA lt_html TYPE STANDARD TABLE OF string WITH EMPTY KEY.

    "------------------------------------------------------------
    " Apertura HTML
    "------------------------------------------------------------
    APPEND `<!doctype html>` TO lt_html.
    APPEND `<html lang="it">` TO lt_html.
    APPEND `<head><meta charset="utf-8"></head>` TO lt_html.

    APPEND `<body style="font-family:Arial,sans-serif;font-size:14px;color:#213446;">`
      TO lt_html.

    "------------------------------------------------------------
    " Testo introduttivo
    "------------------------------------------------------------
    APPEND `<p>Il job di contabilizzazione facsimili ha registrato `
        && `una mancata corrispondenza in SAP FI `
        && `per i seguenti facsimili:</p>`
      TO lt_html.

    "------------------------------------------------------------
    " Apertura tabella
    "------------------------------------------------------------
    APPEND `<table cellspacing="0" cellpadding="0" `
        && `style="border-collapse:collapse;font:14px Arial,sans-serif;">`
      TO lt_html.

    "------------------------------------------------------------
    " Intestazione colonne
    "------------------------------------------------------------
    APPEND `<thead><tr>` TO lt_html.

    APPEND c_th && `Numero facsimile</th>`
      TO lt_html.

    APPEND c_th && `Competenza facsimile</th>`
      TO lt_html.

    APPEND c_th && `Importo facsimile</th>`
      TO lt_html.

    APPEND c_th && `Numero documento SAP</th>`
      TO lt_html.

    APPEND c_th && `Importo documento SAP</th>`
      TO lt_html.

    APPEND c_th && `Data registrazione doc.</th>`
      TO lt_html.

    APPEND `</tr></thead><tbody>` TO lt_html.

    "------------------------------------------------------------
    " Dettaglio facsimili
    "------------------------------------------------------------
    LOOP AT gt_mismatch ASSIGNING FIELD-SYMBOL(<m>).

      DATA(lv_fs) = escape(
        val    = |{ <m>-zidfs }|
        format = cl_abap_format=>e_html_text ).

      DATA(lv_comp) = escape(
        val    = |{ <m>-zamcf }|
        format = cl_abap_format=>e_html_text ).

      DATA(lv_doc) = escape(
        val    = |{ <m>-document }|
        format = cl_abap_format=>e_html_text ).

      DATA(lv_date) = COND string(
        WHEN <m>-budat IS INITIAL
        THEN ``
        ELSE |{ <m>-budat COUNTRY = c_it }| ).

      APPEND `<tr>` TO lt_html.

      " Numero facsimile
      APPEND c_td && lv_fs && `</td>`
        TO lt_html.

      " Competenza facsimile
      APPEND c_td && lv_comp && `</td>`
        TO lt_html.

      " Importo facsimile
      APPEND c_num
          && |{ <m>-ztotfs DECIMALS = 2 COUNTRY = c_it }</td>|
        TO lt_html.

      " Numero documento SAP
      APPEND c_td && lv_doc && `</td>`
        TO lt_html.

      " Importo documento SAP
      APPEND c_num
          && |{ <m>-amount DECIMALS = 2 COUNTRY = c_it }</td>|
        TO lt_html.

      " Data registrazione documento
      APPEND c_td && lv_date && `</td>`
        TO lt_html.

      APPEND `</tr>` TO lt_html.

    ENDLOOP.

    "------------------------------------------------------------
    " Chiusura tabella
    "------------------------------------------------------------
    APPEND `</tbody></table>` TO lt_html.

    "------------------------------------------------------------
    " Testo conclusivo
    "------------------------------------------------------------
    APPEND `<p style="font-size:12px;color:#526476;">`
        && `Questo messaggio è generato automaticamente.`
        && `</p>`
      TO lt_html.

    APPEND `</body></html>` TO lt_html.

    "------------------------------------------------------------
    " Restituzione HTML
    "------------------------------------------------------------
    rv_html = concat_lines_of(
      table = lt_html
      sep   = cl_abap_char_utilities=>cr_lf ).

  ENDMETHOD.

ENDCLASS.
