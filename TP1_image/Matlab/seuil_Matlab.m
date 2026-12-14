close all;

%Ouverture d'une image au format couleur
ima=single(imread('../Image/ferrari.jpg'));
ima=ima./255;

%Affichage d'une image couleur avec image
figure('name','RGB in','numbertitle','off');image(ima);


%Taille d'une image
taille=size(ima);
display(taille);
seuil = 0.7;

ima_r=ima(:,:,1);
ima_g=ima(:,:,2);
ima_b=ima(:,:,3);

%Affichage d'un niveau de couleur de l'image 
figure('name','R','numbertitle','off');imagesc(ima_r);colormap gray  %Niveau de rouge
figure('name','G','numbertitle','off');imagesc(ima_g);colormap gray  %Niveau de vert
figure('name','B','numbertitle','off');imagesc(ima_b);colormap gray  %Niveau de bleu

%Taille d'une image
taille=size(ima);
display(taille);



%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% V1
%tic toc pour mesurer le temps de calcul  
tic;  

ima_out = ima;
for x = 1:taille(1)
	for y = 1:taille(2)
		p = ima(x, y, :);
        n = p(1) / sqrt(p(1)^2 + p(2)^2 + p(3)^2);
        if n > seuil
		    ima_out(x, y, :) = cat(3, p(1), p(1), p(3));
        end
	end
end

toc;
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
figure('name','RGB out (v1)','numbertitle','off');image(ima_out);

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% V2
%tic toc pour mesurer le temps de calcul  
tic;  

ima_out = ima;
for x = 1:taille(1)
	for y = 1:taille(2)
        n = ima_out(x, y, 1) / sqrt(ima_out(x, y, 1)^2 + ima_out(x, y, 2)^2 + ima_out(x, y, 3)^2);
        if n > seuil
            ima_out(x, y, 2) = ima_out(x, y, 1);
        end
	end
end

toc;
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
figure('name','RGB out (v2)','numbertitle','off');image(ima_out);


%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% V3
%tic toc pour mesurer le temps de calcul  
tic;  

ima_out = ima;
n = ima_r ./ sqrt(ima_r.^2 + ima_g.^2 + ima_b.^2);
mask = n > seuil;

ima_g(mask) = ima_r(mask);
ima_out = cat(3, ima_r, ima_g, ima_b);

toc;
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
figure('name','RGB out (v3)','numbertitle','off');image(ima_out);


%Sauvegarde d'une image au format jpg
imwrite(ima_out,'../Image/ferrari_out.jpg','jpg');



%Sauvegarde d'une image au format raw
fid = fopen('../Image/ferrari_out.raw', 'w');
fwrite(fid, ima_out, 'single');
fclose(fid);

