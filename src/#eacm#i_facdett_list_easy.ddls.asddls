@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Facsimile di dettaglio - totale cliente'
@Metadata.ignorePropagatedAnnotations: true
define view entity /EACM/I_FACDETT_LIST_EASY
  as select from /EACM/I_FACDET_IMPDIV as dp

    inner join   /EACM/I_SDTYPESIGN    as sign on dp.vbtyp = sign.vbtyp

  association to parent /EACM/I_FACDETT_CLI as _Clienti on  $projection.bukrs = _Clienti.bukrs
                                                        and $projection.zidfs = _Clienti.zidfs
                                                        and $projection.zamcf = _Clienti.zamcf
                                                        and $projection.Kunrg = _Clienti.kunrg

{
  key    dp.bukrs,
  key    dp.vbeln,
  key    dp.zidfs,
  key    dp.zamcf,
         dp.Kunrg,

         case when dp.zclpr = 'SB'  //1
         then
           case dp.vbtyp //2
           when 'O' then 'NC'
           when 'N' then 'NC'
           when 'M' then
         //               case when dp.ziprv = 0
         //               then 'IP'
         //               else 'FT'
         //               end
            case //3
                when sum( //IP
                   case
                     when dp.AnticipoManuale = 'X'
                       then curr_to_decfloat_amount( dp.zimanf ) * sign.segno
                     else curr_to_decfloat_amount( dp.ziprvf ) * sign.segno
                   end
                 ) = 0
                   then 'IP'

                 when sum( //FT
                   case
                     when dp.AnticipoManuale = 'X'
                       then curr_to_decfloat_amount( dp.zimanf ) * sign.segno
                     else curr_to_decfloat_amount( dp.ziprvf ) * sign.segno
                   end
                 ) > 0
                   then 'FT'

                 when sum( //IN
                   case
                     when dp.AnticipoManuale = 'X'
                       then curr_to_decfloat_amount( dp.zimanf ) * sign.segno
                     else curr_to_decfloat_amount( dp.ziprvf ) * sign.segno
                   end
                 ) < 0
                   then 'IN'
              else '' end //3
           else '**' //2
           end //2
         else '' //1
         end                                                       as Type,

         dp.fkdat,
         dp.Waerkf,

         @Semantics.amount.currencyCode: 'Waerkf'
         // Importo documento
         max(
             case when dp.AnticipoManuale = 'X'
             then curr_to_decfloat_amount( dp.zimanf ) * sign.segno
             else curr_to_decfloat_amount( dp.zlordf ) * sign.segno
         //             end                                               as Importo,
         end )                                                     as Importo,

         dp.ztprv,

         @Semantics.amount.currencyCode: 'Waerkf'
         sum(  curr_to_decfloat_amount( dp.zimppf ) * sign.segno ) as zimppf, //Imponibile
         //Importo rata
         @Semantics.amount.currencyCode: 'Waerkf'
         sum(
         case
           when dp.zimcof = 0
             then curr_to_decfloat_amount( dp.zimppf ) * sign.segno
           else
             curr_to_decfloat_amount( dp.ziprvf )
               * get_numeric_value( dp.zimppf )
               / get_numeric_value( dp.zimcof )
               * sign.segno
         //         end                                               as Rata,
         end )                                                     as Rata,
         //Importo provvigione
         @Semantics.amount.currencyCode: 'Waerkf'
         sum(
         case when dp.AnticipoManuale = 'X'
         then curr_to_decfloat_amount( dp.zimanf ) * sign.segno
         else curr_to_decfloat_amount( dp.ziprvf ) * sign.segno
         //         end                                               as ziprvf
         end )                                                     as ziprvf,
         _Clienti

}
group by
  dp.bukrs,
  dp.vbeln,
  dp.zidfs,
  dp.zamcf,
  dp.Kunrg,
  dp.vbtyp,
  dp.zclpr,
  dp.fkdat,
  dp.Waerkf,
  dp.ztprv



//  and dp.zidfs =  '0674'
//  and dp.zamcf =  '202602'
