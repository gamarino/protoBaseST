"-- modules/erp_labels.st: the registry module erp_labels --

proto_db v2.0.0rc6 examples/tutorial/erp_labels.py, in the Smalltalk module spelling (S1, decision P2-1; the
spelling section's own sample): behaviour added to the opportunities erp_model declares, without touching
erp_model. Chapter 8 of proto_db's complete tutorial installs it. It extends the registry name erp.Opportunity with
a data default and a method; the database stores only the module's name, the code lives here.

  ErpLabelsModule        the module erp_labels (erp_labels.py:9), depends on erp_model
  ErpLabelsOpportunity   its extension of erp.Opportunity (:12-17): currency 'ARS' (a data default) and label (a
                         method, [:this | ...])

The label joins the number's printString, the title and the stage, as Python's f-string formats the int and the
two strings."

Import from: 'protobase/modules/erp_model'.

PBModule subclass: #ErpLabelsModule.
ErpLabelsModule class >> moduleName  ^ 'erp_labels'.
ErpLabelsModule class >> depends     ^ #('erp_model').
ErpLabelsModule class >> extensions  ^ { ErpLabelsOpportunity }.

"erp_labels.py:12-17 (@labels.extends('erp.Opportunity') class Opportunity)."
PBExtension subclass: #ErpLabelsOpportunity.
ErpLabelsOpportunity class >> extends  ^ 'erp.Opportunity'.
ErpLabelsOpportunity class >> currency ^ 'ARS'.                       "a data default"
ErpLabelsOpportunity class >> label                                      "a method"
  ^ [:this | '#' , this number printString , ' ' , this title , ' (' , this stage , ')'].
