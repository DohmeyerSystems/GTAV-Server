local L0_1, L1_1, L2_1, L3_1, L4_1, L5_1, L6_1, L7_1, L8_1
L0_1 = GetCurrentResourceName
L0_1 = L0_1()
L1_1 = {}
L2_1 = {}
L3_1 = vector3
L4_1 = -679.699
L5_1 = -38.8522
L6_1 = 38.42659
L3_1 = L3_1(L4_1, L5_1, L6_1)
L2_1.origin = L3_1
L3_1 = {}
L4_1 = "digitaln_radio_inside"
L5_1 = "digitaln_radio_outside"
L3_1[1] = L4_1
L3_1[2] = L5_1
L2_1.names = L3_1
L3_1 = {}
L4_1 = vector3
L5_1 = 2081.78442
L6_1 = 3318.554
L7_1 = 46.057514
L4_1 = L4_1(L5_1, L6_1, L7_1)
L3_1.origin = L4_1
L4_1 = {}
L5_1 = "digitaln_sandy_radio_inside"
L6_1 = "digitaln_sandy_radio_outside"
L4_1[1] = L5_1
L4_1[2] = L6_1
L3_1.names = L4_1
L4_1 = {}
L5_1 = vector3
L6_1 = -304.3526681048877
L7_1 = 6121.638090805476
L8_1 = 31.686122399999995
L5_1 = L5_1(L6_1, L7_1, L8_1)
L4_1.origin = L5_1
L5_1 = {}
L6_1 = "digitaln_paleto_radio_inside"
L7_1 = "digitaln_paleto_radio_outside"
L5_1[1] = L6_1
L5_1[2] = L7_1
L4_1.names = L5_1
L1_1[1] = L2_1
L1_1[2] = L3_1
L1_1[3] = L4_1
L2_1 = false
function L3_1(A0_2, A1_2)
  local L2_2, L3_2, L4_2, L5_2, L6_2, L7_2, L8_2, L9_2, L10_2
  L2_2 = ipairs
  L3_2 = A0_2.names
  L2_2, L3_2, L4_2, L5_2 = L2_2(L3_2)
  for L6_2, L7_2 in L2_2, L3_2, L4_2, L5_2 do
    L8_2 = SetStaticEmitterEnabled
    L9_2 = L7_2
    L10_2 = A1_2
    L8_2(L9_2, L10_2)
  end
  A0_2.enabled = A1_2
end
L4_1 = CreateThread
function L5_1()
  local L0_2, L1_2, L2_2, L3_2, L4_2, L5_2, L6_2, L7_2, L8_2, L9_2, L10_2, L11_2, L12_2
  while true do
    L0_2 = L2_1
    if L0_2 then
      break
    end
    L0_2 = GetEntityCoords
    L1_2 = PlayerPedId
    L1_2, L2_2, L3_2, L4_2, L5_2, L6_2, L7_2, L8_2, L9_2, L10_2, L11_2, L12_2 = L1_2()
    L0_2 = L0_2(L1_2, L2_2, L3_2, L4_2, L5_2, L6_2, L7_2, L8_2, L9_2, L10_2, L11_2, L12_2)
    L1_2 = ipairs
    L2_2 = L1_1
    L1_2, L2_2, L3_2, L4_2 = L1_2(L2_2)
    for L5_2, L6_2 in L1_2, L2_2, L3_2, L4_2 do
      L7_2 = L6_2.origin
      L7_2 = L0_2 - L7_2
      L7_2 = #L7_2
      L7_2 = L7_2 < 80.0
      if L7_2 then
        L8_2 = GetInteriorAtCoordsWithTypehash
        L9_2 = L6_2.origin
        L9_2 = L9_2.x
        L10_2 = L6_2.origin
        L10_2 = L10_2.y
        L11_2 = L6_2.origin
        L11_2 = L11_2.z
        L12_2 = 835341623
        L8_2 = L8_2(L9_2, L10_2, L11_2, L12_2)
        if L8_2 then
          goto lbl_34
        end
      end
      L8_2 = 0
      ::lbl_34::
      L9_2 = Config
      L9_2 = L9_2.ShopRadio
      L9_2 = L7_2 or L9_2
      L9_2 = IsInteriorReady
      L10_2 = L8_2
      L9_2 = false ~= L9_2 and L7_2 and 0 ~= L8_2 and L9_2
      if not L9_2 then
        L10_2 = L6_2.enabled
        if not L10_2 then
          goto lbl_57
        end
      end
      L10_2 = L3_1
      L11_2 = L6_2
      L12_2 = L9_2
      L10_2(L11_2, L12_2)
      ::lbl_57::
    end
    L1_2 = Wait
    L2_2 = 1000
    L1_2(L2_2)
  end
end
L4_1(L5_1)
L4_1 = AddEventHandler
L5_1 = "onResourceStop"
function L6_1(A0_2)
  local L1_2, L2_2, L3_2, L4_2, L5_2, L6_2, L7_2, L8_2, L9_2
  L1_2 = L0_1
  if A0_2 ~= L1_2 then
    return
  end
  L1_2 = true
  L2_1 = L1_2
  L1_2 = ipairs
  L2_2 = L1_1
  L1_2, L2_2, L3_2, L4_2 = L1_2(L2_2)
  for L5_2, L6_2 in L1_2, L2_2, L3_2, L4_2 do
    L7_2 = L3_1
    L8_2 = L6_2
    L9_2 = false
    L7_2(L8_2, L9_2)
  end
end
L4_1(L5_1, L6_1)
